# Terraform

O Terraform é aplicado em quatro camadas, cada uma com seu estado no Cloudflare R2:

| Camada | Pasta | O que cria |
| --- | --- | --- |
| shared | `deployments/shared` | Bucket R2 do estado, repositórios ECR e bucket S3 de backup DR do Velero (`us-west-2`) |
| infra | `deployments/solidarytech-infra` | VPC, VPC Endpoints (S3/DynamoDB), NAT Gateway, EKS, ArgoCD, RDS, SQS (+ DLQ), DynamoDB, KMS, Secrets Manager, FinOps Budget e IAM Roles (incluindo Velero) |
| app | `deployments/solidarytech-app` | Applications do ArgoCD (`k8s/helm` e `k8s`) e Lambda de self-healing (`donation-service`) |
| aiops | `deployments/solidarytech-aiops` | Policy, condições baseline/SLO e workflow do New Relic Applied Intelligence |

Os módulos usados pelas camadas ficam em `modules/`.

## Tags FinOps

Todos os providers AWS aplicam `default_tags` obrigatórias (com validação não vazia):

| Tag | Valor (`prod`) | Valor (`dr`) |
| --- | --- | --- |
| `Project` | `SolidaryTech` | `SolidaryTech` |
| `Environment` | `Production` | `DR` |
| `CostCenter` | `NGO-Core` | `NGO-Core` |
| `ManagedBy` | `Terraform` | `Terraform` |

## Rede

- Subnets públicas: Load Balancers e NAT Gateway.
- Subnets privadas: nodes do EKS e RDS PostgreSQL (`ngo_db` e `donation_db`).
- Gateway Endpoints para S3 e DynamoDB associados às route tables privadas.
- `single_nat_gateway`: `false` em `prod` (`us-east-1`, `10.42.0.0/16`) e `true` em `dr` (`us-west-2`, `10.43.0.0/16`).

```text
Entrada: Internet -> Load Balancer público -> Ingress Nginx -> Service -> Pod
Saída:   Pod -> node privado -> NAT Gateway / VPC Endpoint -> AWS e New Relic
```

## Rodar sem o pipeline

```bash
cd deployments/solidarytech-infra
terraform init -backend-config="key=solidarytech/infra/prod/terraform.tfstate"
terraform plan -var-file=prod.tfvars
terraform apply -var-file=prod.tfvars
```

## Ativar DR (Warm Standby — `us-west-2`)

```bash
./scripts/dr-failover.sh
```

Para executar também o restore do Velero:

```bash
./scripts/dr-failover.sh --restore --backup-name <nome-do-backup>
```

## AIOps (New Relic)

```bash
cd deployments/solidarytech-aiops
cp prod.tfvars.example prod.tfvars
export TF_VAR_newrelic_api_key="NRAK-..."
terraform init -backend-config="key=solidarytech/aiops/prod/terraform.tfstate"
terraform apply -var-file=prod.tfvars
```
