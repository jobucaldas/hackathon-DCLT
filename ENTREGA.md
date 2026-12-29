# Hackathon - Fase 5 (SolidaryTech)

Grupo:

- Gabriel Espanguero Gonzalez (RM 370713) - @gabriegonza no discord
- João Victor Bueno de Caldas (RM 372873) - @jobue no discord

Repositório: [hackathon-DCLT](https://github.com/jobucaldas/hackathon-DCLT/tree/t5)

Vídeo: A definir

## Visão Geral e Fundação DevOps

Plataforma **SolidaryTech** para gestão de ONGs, doações e voluntários em arquitetura de microsserviços (monorepo na branch `t5`), com fundação DevOps, SRE, FinOps, AIOps/ITSM e Disaster Recovery cross-region.

```text
Cliente
  -> Ingress Nginx (EKS)
       /ngos       -> ngo-service (Python 3.12/Flask, 8081)       -> RDS PostgreSQL (ngo_db)
       /donations  -> donation-service (Go 1.24, 8082) [Hot Path] -> RDS PostgreSQL (donation_db)
                                                                  -> AWS SQS (solidarytech-prod-donations + DLQ)
       /volunteers -> volunteer-service (Python 3.12/Flask, 8083) -> AWS DynamoDB (SolidaryTechVolunteers)

Observabilidade, AIOps e Auto-Recuperação:
Serviços (SDK OpenTelemetry)
  -> OTel Collector (DaemonSet)
       traces   -> New Relic (APM, Service Map, Applied Intelligence)
       traces   -> spanmetrics -> métricas de requisição
       métricas -> Prometheus -> Grafana
       logs     -> Loki -> Grafana
Prometheus (SLO/burn-rate/alertas) -> Alertmanager
  -> Jira Service Management (incidente P1/P3)
  -> Discord (notificação)
  -> AWS Lambda (solidarytech-prod-self-healing) -> RDS / rollout restart donation-service
```

Principais pilares implementados:

- **Containerização endurecida:** builds multi-stage em `ngo-service`, `donation-service` e `volunteer-service`, execução não-root (`UID/GID 10000`) e `readOnlyRootFilesystem: true` no Kubernetes.
- **IaC em 4 camadas (Terraform):** `shared` (Cloudflare R2, ECR, S3 DR), `solidarytech-infra` (VPC, VPC Endpoints, KMS, EKS, RDS, SQS+DLQ, DynamoDB, Secrets Manager, AWS Budgets, ArgoCD), `solidarytech-app` (Applications ArgoCD e Lambda self-healing) e `solidarytech-aiops` (New Relic Applied Intelligence).
- **CI/CD DevSecOps:** 9 workflows em `.github/workflows/` cobrindo lint, SAST/SCA/IaC scans, `terraform plan/apply/destroy`, build/push no ECR, deploy contínuo e simulação real de falha.
- **GitOps (ArgoCD):** sincronização automatizada da branch `t5` com `operators` (`k8s/helm`, sync-wave `-1`) e `solidarytech` (`k8s`, sync-wave `0`), com `prune` e `selfHeal` habilitados.
- **Observabilidade unificada:** OpenTelemetry Collector como DaemonSet roteando traces para New Relic, métricas derivadas (`spanmetrics`) para Prometheus, logs para Loki e visualização consolidada no Grafana.

## SRE: Confiabilidade, Golden Metrics e MTTR

### SLI, SLO, Error Budget e SLA (`donation-service` — Hot Path)

| Indicador | SLI (fonte Prometheus / OTel) | SLO (30 dias) | Error Budget (30 dias) | SLA |
| --- | --- | --- | --- | --- |
| Disponibilidade | `1 - (5xx / total)` via `traces_span_metrics_calls_total` | `99.9%` | `0.1%` (`43.2 min/mês`) | `99.5%` |
| Latência | Requisições `<= 300ms` via `traces_span_metrics_duration_milliseconds_bucket{le="300"}` | `99.0%` | `1.0%` | `95.0%` `<= 500ms` |

As recording rules ficam em `k8s/observability/slo-rules.yaml` (`sli:donation_service:availability:ratio_rate{5m,30m,1h,6h}`, `sli:donation_service:latency_300ms:ratio_rate{5m,30m,1h}`, `slo:donation_service:availability:burn_rate_{5m,30m,1h,6h}` e `error_budget_remaining` sobre a janela de retenção de 24h do Prometheus).

### Golden Metrics e Alertas Multi-Window Multi-Burn-Rate

- **Latency:** p50/p95/p99 via `traces_span_metrics_duration_milliseconds_bucket` (buckets explícitos de `50ms` a `5s`).
- **Traffic:** taxa de requisições por serviço (RPS) a partir de `traces_span_metrics_calls_total`.
- **Errors:** taxa de respostas `5xx` por serviço via `traces_span_metrics_calls_total`.
- **Saturation:** uso de CPU, memória, restarts e réplicas HPA via `node-exporter` e `kube-state-metrics`.

Regras declaradas em `k8s/observability/alerts.yaml`:

| Alerta | Condição | Janela (`for`) | Severidade |
| --- | --- | --- | --- |
| `DonationAvailabilityFastBurn` | `burn_rate_5m > 14.4` e `burn_rate_1h > 14.4` | `2m` | `critical` |
| `DonationAvailabilitySlowBurn` | `burn_rate_30m > 6` e `burn_rate_6h > 6` | `15m` | `warning` |
| `DonationLatencySLOBreach` | `p95 > 300ms` em `donation-service` | `5m` | `warning` |
| `ServiceHighErrorRate` | `5xx > 5%` em qualquer serviço | `2m` | `critical` |
| `ServiceHighLatency` | `p95 > 1s` em qualquer serviço | `5m` | `warning` |
| `PodRestartingFrequently` | `> 3` restarts em `15m` (`solidarytech-*`) | `1m` | `critical` |
| `PodNotReady` | Pod não pronto (`solidarytech-*`) | `5m` | `warning` |

A visualização consolidada fica no dashboard **SolidaryTech - SRE & Error Budget** (`k8s/observability/dashboards/solidarytech-sre.json`), complementada por **SolidaryTech - Saude do ecossistema** (`k8s/observability/dashboards/solidarytech-overview.json`).

### Redução de MTTR

1. **Detecção (< 2 min):** alertas `DonationAvailabilityFastBurn` e `ServiceHighErrorRate` no Prometheus + anomalias baseline no New Relic Applied Intelligence.
2. **Correlação:** traces distribuídos no New Relic e logs indexados por `k8s_namespace_name` no Loki via OTel Collector (`k8sattributes`).
3. **Notificação e triagem automática:** Alertmanager abre incidente no Jira Service Management (`P1`/`P3`) e envia alerta ao Discord com `send_resolved: true`.
4. **Remediação automática:** Lambda `solidarytech-prod-self-healing` atua em alertas `ServiceHighErrorRate` e `DonationAvailabilityFastBurn` de `donation-service`:
   - RDS `stopped`: inicia `solidarytech-prod-donation-service-db`.
   - RDS em transição (`stopping`/`starting`): retorna HTTP `503` para retry imediato pelo Alertmanager.
   - RDS `available`: executa rollout restart em `deployment/donation-service` com cooldown de 10 minutos (`600s`).
5. **Validação real:** workflow `.github/workflows/simulate-donation-failure.yaml` para o RDS de doações e envia carga em `POST /donations` por 20 minutos (`1200s`) até disparo do alerta, atuação da Lambda e resolução automática.

## FinOps: Tagging, Rightsizing e Forecast

### Política de Tagging e Orçamento

Todos os providers AWS aplicam `default_tags` obrigatórias com validação em `var.finops_tags`:

| Tag | Valor (`prod`) | Valor (`dr`) |
| --- | --- | --- |
| `Project` | `SolidaryTech` | `SolidaryTech` |
| `Environment` | `Production` | `DR` |
| `CostCenter` | `NGO-Core` | `NGO-Core` |
| `ManagedBy` | `Terraform` | `Terraform` |

Orçamento configurado via `aws_budgets_budget` (`terraform/modules/finops-budget`), filtrado por `Project=SolidaryTech`:

- Limite mensal: **$250 USD/mês**.
- Alertas: **80%** real (`ACTUAL`), **100%** real (`ACTUAL`) e **100%** projetado (`FORECASTED`).

### Rightsizing no Kubernetes

Cada namespace possui `LimitRange` e `HorizontalPodAutoscaler` dimensionados por perfil de runtime:

| Serviço | Runtime | Réplicas | PDB | Requests (CPU/Mem) | Limits (CPU/Mem) | HPA | LimitRange (min / max) |
| --- | --- | ---: | --- | --- | --- | --- | --- |
| `ngo-service` | Python 3.12 / Flask | `1` | — | `100m` / `128Mi` | `300m` / `256Mi` | `1–4` (70% CPU) | `50m/64Mi` a `1/512Mi` |
| `donation-service` | Go 1.24 | `2` | `minAvailable: 1` | `100m` / `64Mi` | `500m` / `128Mi` | `2–10` (60% CPU) | `50m/32Mi` a `1/512Mi` |
| `volunteer-service` | Python 3.12 / Flask | `1` | — | `100m` / `128Mi` | `300m` / `256Mi` | `1–4` (70% CPU) | `50m/64Mi` a `1/512Mi` |

### Forecast Mensal (`us-east-1`, produção)

Estimativa mensal baseline sob demanda:

| Recurso | Especificação | Custo estimado (USD/mês) |
| --- | --- | ---: |
| EKS Control Plane | 1 cluster (`solidarytech-prod-eks`) | `$73` |
| Compute EKS (EC2) | 3x `t3.medium` (On-Demand) | `$91` |
| NAT Gateways | 2x NAT Gateway (multi-AZ) | `$66` |
| RDS PostgreSQL 16 | 2x `db.t4g.micro` + 20GB `gp3` | `$29` |
| DynamoDB | `SolidaryTechVolunteers` (`PAY_PER_REQUEST`, PITR) | `$3` |
| SQS | `solidarytech-prod-donations` + DLQ | `$1` |
| Secrets Manager | Secrets de aplicação e observabilidade | `$4` |
| S3 Velero DR (`us-west-2`) | `solidarytech-velero-backups-dr` (versionado + lifecycle) | `$2` |
| KMS, ECR, Lambda e CloudWatch | Chaves, imagens, self-healing e logs | `$10` |
| **Total baseline** | | **`$279`** |

### Otimizações Nativas AWS

| Ação | Impacto mensal (USD) | Status |
| --- | ---: | --- |
| VPC Gateway Endpoints (S3 e DynamoDB) | Elimina tráfego S3/DynamoDB no NAT | Aplicado |
| Lifecycle S3 Velero (`STANDARD_IA` 30d / expiração 90d) | Controla retenção cross-region | Aplicado |
| Compute Savings Plans (1 ano, No Upfront, ~28% EC2) | `-$25` | Recomendado |
| `single_nat_gateway = true` (DR / não-crítico) | `-$33` | Aplicado em DR (`dr.tfvars`) |
| Migração dos nós EKS para Graviton `t4g.medium` | `-$18` | Recomendado |
| **Total otimizado projetado** | **`$203`** | |

## ITSM e AIOps: Gestão Preditiva de Incidentes

### Configuração AIOps (New Relic Applied Intelligence)

Provisionado em `terraform/deployments/solidarytech-aiops` (módulo `terraform/modules/aiops-newrelic`), recebendo traces OTLP diretamente do OTel Collector (`https://otlp.nr-data.net`):

- **Policy:** `SolidaryTech - AIOps Predictive` (`PER_CONDITION_AND_TARGET`).
- **Condição `p95 Latency Anomaly`:** `newrelic_nrql_alert_condition` tipo `baseline` (`UPPER_ONLY`) sobre `SELECT percentile(duration, 95) FROM Transaction WHERE appName = 'donation-service'` (warning `> 2` desvios, critical `> 3` desvios por 5 min).
- **Condição `Error Rate Anomaly`:** `newrelic_nrql_alert_condition` tipo `baseline` (`UPPER_ONLY`) sobre `SELECT percentage(count(*), WHERE error IS true) FROM Transaction WHERE appName = 'donation-service'` (warning `> 2` desvios, critical `> 3` desvios por 5 min).
- **Condição `SLO Availability Fast Burn`:** `static` sobre taxa de erro de `donation-service` (threshold configurável via `error_budget_burn_threshold`).
- **Workflow `SolidaryTech - AIOps Incident Routing`:** encaminha issues para canais webhook do Jira Service Management e Discord.

### Ciclo de Vida do Incidente

```text
Detecção AIOps (baseline NRQL) / SLO Burn-Rate (Prometheus)
  -> Correlação e agrupamento (Alertmanager: alertname + service_name)
  -> Triagem ITSM no Jira Service Management (P1 / P2 / P3)
  -> Notificação Discord + acionamento Lambda self-healing (donation-service)
  -> Mitigação e verificação de recuperação (SLIs, traces e logs Loki)
  -> Comunicação às ONGs afetadas
  -> Post-Mortem Blameless e ações corretivas no backlog (Git/Terraform)
```

### Matriz de Severidade e SLAs de Resposta

| Severidade | Gatilho | Resposta inicial | Atualização | Canal / Ação |
| --- | --- | --- | --- | --- |
| `P1` (Crítica) | Indisponibilidade de `donation-service`, `DonationAvailabilityFastBurn`, `ServiceHighErrorRate` | `<= 15 min` | A cada `30 min` | JSM P1 + Discord + Lambda self-healing |
| `P2` (Alta) | Degradação relevante em `ngo-service`/`volunteer-service` ou anomalia AIOps `critical` | `<= 30 min` | A cada `1 h` | JSM + Discord + investigação SRE |
| `P3` (Média) | `DonationAvailabilitySlowBurn`, `DonationLatencySLOBreach`, `ServiceHighLatency`, `PodNotReady` | `<= 2 h` | A cada `4 h` | JSM P3 + Discord + ação planejada |

## Multicloud, Segurança e Disaster Recovery (DR)

### Plano de Continuidade de Negócios (PCN)

| Serviço / Componente | Criticidade | RPO | RTO | Mecanismo principal |
| --- | --- | --- | --- | --- |
| `donation-service` + `donation_db` | Tier 0 | `5 min` | `15 min` | Backup Velero horário, RDS 7d, SQS+DLQ, Warm Standby `us-west-2` |
| `volunteer-service` + `SolidaryTechVolunteers` | Tier 1 | `5 min` | `15 min` | DynamoDB PITR (`PAY_PER_REQUEST`), GSI `ngo_id-index`, backup diário |
| `ngo-service` + `ngo_db` | Tier 1 | `15 min` | `30 min` | RDS 7d, backup diário Velero, Warm Standby `us-west-2` |
| Observabilidade / CI-CD | Tier 2 | `24 h` | `60 min` | Recriação via GitOps (ArgoCD branch `t5`) e workflows GitHub Actions |

**Critérios de acionamento de DR:** indisponibilidade regional confirmada em `us-east-1` ou falha persistente do plano de controle EKS/RDS acima de 15 minutos no Tier 0 sem recuperação automática.

**Papéis durante incidente/DR:**

- **Comandante de Incidente (IC):** aciona DR, coordena decisões e valida critérios de saída.
- **Engenheiro SRE / Plataforma:** executa `./scripts/dr-failover.sh`, valida ArgoCD, External Secrets e restore Velero.
- **Comunicação (ITSM):** atualiza ticket JSM, canal Discord e stakeholders/ONGs.

**Procedimento de failover (`us-east-1` -> `us-west-2`):**

1. Provisionar infraestrutura Warm Standby em `us-west-2` e sincronizar aplicações via `./scripts/dr-failover.sh`.
2. Executar restore dos volumes/workloads a partir do backup Velero em `solidarytech-velero-backups-dr` (`./scripts/dr-failover.sh --restore --backup-name <nome>`).
3. Validar `/health` e fluxos críticos (`/donations`, `/ngos`, `/volunteers`) no Ingress do cluster `solidarytech-dr-eks`.
4. Atualizar endpoint DNS para o Load Balancer de `us-west-2`.

**Procedimento de failback (`us-west-2` -> `us-east-1`):**

1. Confirmar estabilização da região primária `us-east-1` e saúde dos nós EKS e bancos RDS.
2. Executar novo backup Velero no cluster DR para capturar estado mais recente.
3. Reaplicar `prod.tfvars` se necessário, restaurar backup recente em `us-east-1` e validar `/health`.
4. Redirecionar tráfego DNS gradualmente para `us-east-1` e manter DR sincronizado.

### Arquitetura Prática de DR e Multicloud

- **State multicloud independente da AWS:** Cloudflare R2 (`solidarytech-tfstate`) armazena o estado remoto das camadas Terraform fora da conta AWS.
- **Backup Cross-Region (Velero):** `k8s/helm/velero.yaml` grava em `solidarytech-velero-backups-dr` (`us-west-2`, versionado, `STANDARD_IA` em 30d e expiração em 90d), com schedules em `k8s/backup/schedule.yaml`:
  - `solidarytech-donation-hourly`: `0 * * * *` (TTL `168h` / 7 dias, namespace `solidarytech-donation`).
  - `solidarytech-daily-full`: `0 3 * * *` (TTL `720h` / 30 dias, namespaces `solidarytech-ngo`, `solidarytech-donation`, `solidarytech-volunteer`).
- **Warm Standby Ativo-Passivo (`us-west-2`):** VPC isolada `10.43.0.0/16`, cluster `solidarytech-dr-eks`, `single_nat_gateway = true` e acionamento automatizado por `./scripts/dr-failover.sh`.

### Segurança

- **Runtime Kubernetes:** `runAsNonRoot: true`, `UID/GID 10000`, `readOnlyRootFilesystem: true`, `allowPrivilegeEscalation: false`, `capabilities.drop: ["ALL"]` e `seccompProfile: RuntimeDefault`.
- **Rede:** `NetworkPolicy` por namespace isolando tráfego entre serviços e dependências; VPC Gateway Endpoints para S3 e DynamoDB.
- **Credenciais e menor privilégio:** AWS Secrets Manager integrado via External Secrets + IRSA dedicado (`app-pods`, `external-secrets`, `velero`); Lambda self-healing restrita via RBAC a `get`/`patch` em `deployment/donation-service` e IAM restrito ao RDS de doações.
- **DevSecOps em CI:** `gitleaks`, `trivy` (fs e imagem), `checkov` (Terraform, Kubernetes e GitHub Actions), `bandit`, `gosec`, `hadolint`, `pip-audit` e `govulncheck`.

## Evidências

### Vídeo de Demonstração

- Link: A definir

### SRE (SLI/SLO, Error Budget, Dashboards e Self-Healing)

<!-- Inserir capturas de: SolidaryTech - SRE & Error Budget, alertas multi-burn-rate e execução de simulate-donation-failure.yaml -->

### FinOps (Tagging, AWS Budgets e Custos)

<!-- Inserir capturas de: AWS Budgets ($250/mês), tags obrigatórias em recursos e Cost Explorer -->

### AIOps e ITSM (New Relic, JSM e Discord)

<!-- Inserir capturas de: New Relic Service Map/Baseline Anomaly, incidente no Jira Service Management e notificação no Discord -->

### Disaster Recovery (Velero Cross-Region e Warm Standby)

<!-- Inserir capturas de: schedules Velero, bucket solidarytech-velero-backups-dr em us-west-2 e execução do dr-failover.sh -->
