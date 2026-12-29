# Hackathon - Fase 5 (SolidaryTech)

Repositório principal da **SolidaryTech**, plataforma de gestão de ONGs, doações e voluntários em arquitetura de microsserviços (monorepo).

Esse repositório inclui os três serviços de aplicação, a infraestrutura como código (Terraform), os manifests Kubernetes (ArgoCD), a stack de observabilidade e SRE, as regras de AIOps, o Lambda de self-healing, os pipelines de CI/CD, a automação de Disaster Recovery e o ambiente local (Docker Compose).

## Grupo

- Gabriel Espanguero Gonzalez - RM 370713 - `@gabriegonza`
- João Victor Bueno de Caldas - RM 372873 - `@jobue`

Repositório: [hackathon-DCLT](https://github.com/jobucaldas/hackathon-DCLT/tree/t5)

## Arquitetura

A plataforma é composta por três microsserviços:

| Serviço | Porta local | Namespace | Rota | Tecnologia | Dependências | Réplicas / HPA | Requests / Limits |
| --- | ---: | --- | --- | --- | --- | --- | --- |
| `ngo-service` | 8081 | `solidarytech-ngo` | `/ngos` | Python 3.12 / Flask / Gunicorn | PostgreSQL (`ngo_db`) | `1` / `1–4` (70% CPU) | `100m`/`128Mi` · `300m`/`256Mi` |
| `donation-service` (Hot Path) | 8082 | `solidarytech-donation` | `/donations` | Go 1.24 | PostgreSQL (`donation_db`) + SQS (`solidarytech-prod-donations` + DLQ) | `2` (PDB `minAvailable: 1`) / `2–10` (60% CPU) | `100m`/`64Mi` · `500m`/`128Mi` |
| `volunteer-service` | 8083 | `solidarytech-volunteer` | `/volunteers` | Python 3.12 / Flask / Gunicorn | DynamoDB (`SolidaryTechVolunteers`, GSI `ngo_id-index`, PITR) | `1` / `1–4` (70% CPU) | `100m`/`128Mi` · `300m`/`256Mi` |

Fluxo de requisições:

```text
Cliente
  -> Ingress Nginx
       /ngos       -> ngo-service (8081)       -> RDS PostgreSQL (ngo_db)
       /donations  -> donation-service (8082)  -> RDS PostgreSQL (donation_db)
                                               -> AWS SQS (solidarytech-prod-donations + DLQ)
       /volunteers -> volunteer-service (8083) -> AWS DynamoDB (SolidaryTechVolunteers)
```

Na AWS, os serviços rodam no EKS. As dependências de dados são externas ao Kubernetes:

- PostgreSQL 16 no RDS (`db.t4g.micro`, `gp3` 20GB, backups 7d, Performance Insights) para `ngo_db` e `donation_db`
- SQS (`solidarytech-prod-donations`) com Dead Letter Queue para eventos de doação
- DynamoDB (`PAY_PER_REQUEST`, PITR e GSI `ngo_id-index`) para voluntários
- ECR para imagens Docker dos três serviços
- Secrets Manager integrado ao Kubernetes por External Secrets + IRSA
- S3 DR (`solidarytech-velero-backups-dr`, `us-west-2`, versionado, `STANDARD_IA` 30d / expiração 90d) para backups do Velero

Observabilidade, AIOps e self-healing:

```text
Serviços (OpenTelemetry)
  -> OTel Collector (DaemonSet)
       -> Prometheus (métricas e SLOs) -> Grafana
       -> Loki (logs)                  -> Grafana
       -> New Relic (traces, Service Map e Applied Intelligence)
Prometheus (alertas / burn rate) -> Alertmanager
  -> Jira Service Management (incidente P1/P3)
  -> Discord (notificação)
  -> AWS Lambda (solidarytech-prod-self-healing)
New Relic Applied Intelligence (baseline NRQL) -> Workflow JSM / Discord
```

## Estrutura do repositório

```text
hackathon-DCLT/
  .github/workflows/      pipelines CI/CD, segurança, Terraform e simulação de falha
  docker-compose.yml      ambiente local com observabilidade
  buildImages.sh
  setupServices.sh
  migrateDB.sh
  scripts/
    dr-failover.sh        provisionamento DR (us-west-2) e restore Velero
  ngo-service/            Python 3.12 / Flask / Gunicorn
  donation-service/       Go 1.24 (Hot Path)
  volunteer-service/      Python 3.12 / Flask / Gunicorn
  k8s/
    app/
      ngo-service/
      donation-service/
      volunteer-service/
    backup/               schedules do Velero
    eso/                  External Secrets (ClusterSecretStore)
    helm/                 componentes do cluster, observabilidade e Velero
    migrations/           SQL dos bancos (ngo.sql, donation.sql)
    observability/        dashboards, regras SLI/SLO, alertas e secrets
  terraform/
    deployments/
      shared/             Cloudflare R2, ECR e S3 DR
      solidarytech-infra/ VPC, Endpoints, KMS, EKS, RDS, SQS, DynamoDB, Secrets, Budgets, ArgoCD
      solidarytech-app/   Applications do ArgoCD e Lambda de self-healing
      solidarytech-aiops/ New Relic Applied Intelligence (baseline NRQL e workflow)
    modules/
      aiops-newrelic/
      argo/
      dr-backup-bucket/
      dynamodb/
      ecr/
      eks/
      finops-budget/
      kms/
      r2/
      rds/
      self-healing/
      sqs/
      vpc/
```

Detalhes por área:

- [k8s/README.md](k8s/README.md): Applications do ArgoCD, rotas do Ingress, rightsizing e comandos úteis
- [terraform/README.md](terraform/README.md): camadas, tags FinOps, rede e execução manual

## Execução local

Clone o repositório na branch `t5`:

```bash
git clone -b t5 https://github.com/jobucaldas/hackathon-DCLT.git
cd hackathon-DCLT
```

Suba os bancos, dependências locais, stack de observabilidade e os três serviços:

```bash
docker compose up -d
```

Crie a tabela `SolidaryTechVolunteers` (com GSI `ngo_id-index`) no DynamoDB Local, valide `/health` e popule dados iniciais:

```bash
./setupServices.sh
```

Valide os endpoints:

```bash
curl http://localhost:8081/health
curl http://localhost:8082/health
curl http://localhost:8083/health

curl http://localhost:8081/ngos
curl http://localhost:8082/donations
curl http://localhost:8083/volunteers/1
```

Ferramentas locais:

| O que | Onde |
| --- | --- |
| Traces | http://localhost:16686 (Jaeger) |
| Alertas e métricas | http://localhost:9090 (Prometheus) |
| Dashboards e logs (Loki) | http://localhost:3000 (Grafana) |
| DynamoDB Local | http://localhost:8000 |

O Compose reutiliza os mesmos dashboards, alertas e regras de SLI/SLO do cluster. O Jaeger substitui o New Relic localmente. Os logs Python chegam ao Loki por OTLP; logs de Go e métricas de CPU/memória/pods são coletados no cluster.

## Ambiente na AWS

- `prod`: região `us-east-1`, cluster EKS `solidarytech-prod-eks`, VPC `10.42.0.0/16` (`single_nat_gateway = false`).
- `dr`: região `us-west-2`, cluster EKS `solidarytech-dr-eks`, VPC `10.43.0.0/16` (`single_nat_gateway = true`).

Mudanças entram por PR na branch `t5` e são aplicadas pelo GitHub Actions.

### Acesso

```bash
aws eks update-kubeconfig --region us-east-1 --name solidarytech-prod-eks
kubectl get applications -n argocd-prod
```

Rotas expostas pelo Ingress Nginx:

```bash
BASE_URL="http://$(kubectl -n ingress-nginx get svc ingress-nginx-controller -o jsonpath='{.status.loadBalancer.ingress[0].hostname}')"

curl -X POST "$BASE_URL/ngos" -H 'Content-Type: application/json' \
  -d '{"name":"Instituto SolidaryTech","email":"contato@solidarytech.org","cause":"Tecnologia Social","city":"Sao Paulo"}'
curl -X POST "$BASE_URL/donations" -H 'Content-Type: application/json' \
  -d '{"ngo_id":1,"amount":100.0,"donor_name":"Maria Silva"}'
curl -X POST "$BASE_URL/volunteers" -H 'Content-Type: application/json' \
  -d '{"name":"Joao Santos","email":"joao@solidarytech.org","ngo_id":1}'
```

### Secrets

Armazenados no AWS Secrets Manager e sincronizados no cluster pelo External Secrets (`ClusterSecretStore/aws-secretstore`). Os secrets `grafana`, `newrelic`, `jsm` e `discord` são criados uma vez e reaproveitados entre ciclos de criação/destruição.

| Secret | Chaves | Origem |
| --- | --- | --- |
| `solidarytech/prod/grafana` | `admin-user`, `admin-password` | Manual (SRE) |
| `solidarytech/prod/newrelic` | `NEW_RELIC_LICENSE_KEY` | Manual (New Relic `INGEST - LICENSE`) |
| `solidarytech/prod/jsm` | `api_key` | Manual (JSM Operations -> Integrations -> Prometheus) |
| `solidarytech/prod/discord` | `webhook_url` | Manual (Discord -> Integrações -> Webhooks) |
| `solidarytech/prod/self-healing` | URL e token da Lambda | Terraform |

Criação inicial e atualização de valor:

```bash
aws secretsmanager create-secret --region us-east-1 --name solidarytech/prod/grafana \
  --secret-string '{"admin-user":"admin","admin-password":"<senha>"}'
aws secretsmanager put-secret-value --region us-east-1 --secret-id solidarytech/prod/grafana \
  --secret-string '{"admin-user":"admin","admin-password":"<nova-senha>"}'
```

### Criar e destruir o ambiente

- **Continuous Deployment (`cd.yaml`)**: provisiona/atualiza `infra` e `app` (`prod` ou `dr`), aguarda o ArgoCD e executa migrações de banco.
- **Deploy Demo Environment (`deploy-demo-environment.yaml`)**: sobe a infraestrutura base (`infra`) manualmente.
- **Terraform Destroy (`tf-destroy.yaml`)**: destrói `app` e `infra` do ambiente selecionado (`prod` ou `dr`).

## GitHub Actions

| Workflow | Quando roda | O que faz |
| --- | --- | --- |
| `ci-services.yaml` | PR/push em serviços (`main`/`t5`) ou manual | Testes, `golint`/`flake8`, `hadolint`, `gosec`/`bandit`, `govulncheck`/`pip-audit`, Trivy (fs e imagem) e push no ECR |
| `lint.yaml` | PR e push (`main`/`t5`) | `pre-commit`, `kube-linter` e `tflint` |
| `sec.yaml` | PR e push (`main`/`t5`) | `gitleaks`, `trivy` e `checkov` (Terraform, Kubernetes e GitHub Actions) |
| `tf-plan.yaml` | PR em `terraform/` ou `workflow_call` | Executa `terraform plan` e comenta o resumo no PR |
| `tf-apply.yaml` | `workflow_call` | Executa `terraform apply` para `infra` ou `app` (`prod` ou `dr`) |
| `cd.yaml` | Push ou manual (`prod`/`dr`) | Deploy completo de `infra`, `app`, sincronização ArgoCD e migrações |
| `deploy-demo-environment.yaml` | Manual (`prod`/`dr`) | Provisiona apenas a camada de infraestrutura |
| `tf-destroy.yaml` | Manual (`prod`/`dr`) | Destrói `app` e `infra` do ambiente selecionado |
| `simulate-donation-failure.yaml` | Manual | Para `solidarytech-prod-donation-service-db` e envia carga em `POST /donations` por 20 minutos |

## Terraform

Aplicado em quatro camadas com estado remoto no Cloudflare R2 (`solidarytech-tfstate`):

- **shared:** bucket R2 do estado, repositórios ECR (`ngo-service`, `donation-service`, `volunteer-service`) e bucket S3 DR (`solidarytech-velero-backups-dr` em `us-west-2`).
- **solidarytech-infra:** VPC, VPC Gateway Endpoints (S3/DynamoDB), KMS, EKS (`t3.medium`, IRSA para `app-pods`, `external-secrets`, `velero`), RDS PostgreSQL 16, SQS (+ DLQ), DynamoDB, Secrets Manager, AWS Budgets (`$250/mês`, alertas 80%/100% real e 100% forecast) e ArgoCD.
- **solidarytech-app:** Applications ArgoCD `operators` (`k8s/helm`, sync-wave `-1`) e `solidarytech` (`k8s`, sync-wave `0`) na branch `t5`, e Lambda `solidarytech-prod-self-healing`.
- **solidarytech-aiops:** Policy, condições `baseline` NRQL e workflow do New Relic Applied Intelligence.

Tags FinOps obrigatórias (`default_tags` + validação em `var.finops_tags`): `Project=SolidaryTech`, `Environment=Production` (ou `DR`), `CostCenter=NGO-Core`, `ManagedBy=Terraform`.

Detalhes e execução local: **[terraform/README.md](terraform/README.md)**.

## Kubernetes

Todos os manifests em `k8s/` são sincronizados pelo ArgoCD a partir da branch `t5`:

- Namespaces isolados por serviço (`solidarytech-ngo`, `solidarytech-donation`, `solidarytech-volunteer`) com `NetworkPolicy`, `LimitRange` e `HorizontalPodAutoscaler`.
- `donation-service` (Hot Path): 2 réplicas mínimas, `PDB minAvailable: 1`, HPA `2–10` (60% CPU), requests `100m`/`64Mi`, limits `500m`/`128Mi`.
- `ngo-service` e `volunteer-service`: 1 réplica mínima, HPA `1–4` (70% CPU), requests `100m`/`128Mi`, limits `300m`/`256Mi`.
- Containers com `runAsNonRoot: true`, `UID/GID 10000`, `readOnlyRootFilesystem: true`, `allowPrivilegeEscalation: false` e `capabilities.drop: ["ALL"]`.
- Velero instalado em `k8s/helm/velero.yaml` com schedules em `k8s/backup/schedule.yaml`.

Detalhes e comandos úteis: **[k8s/README.md](k8s/README.md)**.

## Observabilidade e SRE

| Ferramenta | Finalidade | Acesso |
| --- | --- | --- |
| OTel Collector | Coleta OTLP (DaemonSet), `spanmetrics`, logs e exportação | Interno (`:4317`/`:4318`) |
| Prometheus | Métricas, recording rules de SLI/SLO e alertas | `kubectl port-forward -n monitoring svc/kps-prometheus 9090` |
| Loki | Logs estruturados e logs de contêineres (retenção 24h) | Grafana -> Explore -> Loki |
| Grafana | Dashboards e consulta de logs | `kubectl port-forward -n monitoring svc/kps-grafana 3000:80` |
| Alertmanager | Roteamento de alertas para JSM, Discord e Lambda | `kubectl port-forward -n monitoring svc/kps-alertmanager 9093` |
| New Relic | Traces distribuídos, Service Map e Applied Intelligence | https://one.newrelic.com |

Dashboards provisionados via ConfigMap:

- **SolidaryTech - SRE & Error Budget** (`k8s/observability/dashboards/solidarytech-sre.json`)
- **SolidaryTech - Saude do ecossistema** (`k8s/observability/dashboards/solidarytech-overview.json`)

Consultas de logs no Loki:

```text
{k8s_namespace_name="solidarytech-donation"}
{k8s_namespace_name="solidarytech-ngo"}
{k8s_namespace_name="solidarytech-volunteer"}
```

SLIs e SLOs do `donation-service` (Hot Path), definidos em `k8s/observability/slo-rules.yaml`:

| Indicador | SLI | SLO (30d) | Error Budget | SLA |
| --- | --- | --- | --- | --- |
| Disponibilidade | `1 - (5xx / total)` (`traces_span_metrics_calls_total`) | `99.9%` | `0.1%` (`43.2 min/mês`) | `99.5%` |
| Latência | Requisições `<= 300ms` (`traces_span_metrics_duration_milliseconds_bucket{le="300"}`) | `99.0%` | `1.0%` | `95.0%` `<= 500ms` |

Prometheus e Loki operam com retenção de 24h em armazenamento efêmero. Se a conta New Relic for da região EU, altere `otlp.nr-data.net` para `otlp.eu01.nr-data.net` em `k8s/helm/otel-collector.yaml`.

## Alertas, AIOps e self-healing

Alertas configurados em `k8s/observability/alerts.yaml`:

| Alerta | Condição | Severidade |
| --- | --- | --- |
| `DonationAvailabilityFastBurn` | `burn_rate_5m > 14.4` e `burn_rate_1h > 14.4` por `2m` | `critical` |
| `DonationAvailabilitySlowBurn` | `burn_rate_30m > 6` e `burn_rate_6h > 6` por `15m` | `warning` |
| `DonationLatencySLOBreach` | `p95 > 300ms` em `donation-service` por `5m` | `warning` |
| `ServiceHighErrorRate` | Mais de `5%` de respostas `5xx` por `2m` | `critical` |
| `ServiceHighLatency` | `p95 > 1s` por `5m` | `warning` |
| `PodRestartingFrequently` | Mais de `3` restarts em `15m` (`solidarytech-*`) | `critical` |
| `PodNotReady` | Pod não pronto por `5m` (`solidarytech-*`) | `warning` |

AIOps no New Relic Applied Intelligence (`terraform/deployments/solidarytech-aiops`):

- `donation-service - p95 Latency Anomaly`: `newrelic_nrql_alert_condition` tipo `baseline` (`UPPER_ONLY`).
- `donation-service - Error Rate Anomaly`: `newrelic_nrql_alert_condition` tipo `baseline` (`UPPER_ONLY`).
- `donation-service - SLO Availability Fast Burn`: condição estática de taxa de erro.
- Workflow `SolidaryTech - AIOps Incident Routing` encaminhando issues para JSM e Discord.

Fluxo de self-healing (`solidarytech-prod-self-healing`):

1. `ServiceHighErrorRate` ou `DonationAvailabilityFastBurn` dispara para `donation-service`.
2. Alertmanager notifica JSM (`P1`), Discord e aciona a URL da Lambda autenticada pelo token de `solidarytech/prod/self-healing`.
3. A Lambda verifica `solidarytech-prod-donation-service-db`:
   - `stopped`: inicia a instância RDS;
   - em transição: retorna `503` para retry pelo Alertmanager;
   - `available`: executa rollout restart em `deployment/donation-service` (cooldown de `600s`).

Para validar o fluxo completo em ambiente real, execute o workflow **`simulate-donation-failure.yaml`** e acompanhe:

```bash
aws logs tail /aws/lambda/solidarytech-prod-self-healing --follow
aws rds describe-db-instances --db-instance-identifier solidarytech-prod-donation-service-db --query 'DBInstances[0].DBInstanceStatus'
kubectl get pods -n solidarytech-donation -w
```

Teste de roteamento no Alertmanager (sem parar o RDS):

```bash
kubectl port-forward -n monitoring svc/kps-alertmanager 9093
curl -XPOST localhost:9093/api/v2/alerts -H 'Content-Type: application/json' \
  -d '[{"labels":{"alertname":"ServiceHighErrorRate","service_name":"donation-service","severity":"critical"},"annotations":{"summary":"Teste","description":"Alerta de teste"}}]'
```

Segurança do self-healing:

- URL da Lambda protegida por bearer token (`solidarytech/prod/self-healing`).
- RBAC restrito a `get`/`patch` em `deployment/donation-service` (`k8s/app/donation-service/self-healing-rbac.yaml`).
- Permissão IAM restrita à consulta e inicialização de `solidarytech-prod-donation-service-db`.

## Disaster Recovery

- **State multicloud:** Cloudflare R2 (`solidarytech-tfstate`).
- **Velero cross-region:** `k8s/helm/velero.yaml` armazena backups em `solidarytech-velero-backups-dr` (`us-west-2`, versionado, lifecycle `STANDARD_IA` 30d / expiração 90d).
- **Schedules (`k8s/backup/schedule.yaml`):**
  - `solidarytech-donation-hourly`: `0 * * * *`, namespace `solidarytech-donation`, retenção `168h` (7d).
  - `solidarytech-daily-full`: `0 3 * * *`, namespaces `solidarytech-ngo`, `solidarytech-donation`, `solidarytech-volunteer`, retenção `720h` (30d).

Verificação de backups:

```bash
kubectl get schedules -n velero
kubectl get backups -n velero
```

Acionamento de Warm Standby em `us-west-2` (`solidarytech-dr-eks`, `dr.tfvars`):

```bash
./scripts/dr-failover.sh
```

Provisionamento DR seguido de restore do Velero:

```bash
./scripts/dr-failover.sh --restore --backup-name <nome-do-backup>
```
