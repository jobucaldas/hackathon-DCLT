# Kubernetes

O ArgoCD aplica tudo desta pasta a partir da branch `t5`:

- `app`: Deployments, Services, Ingress, ConfigMaps, ExternalSecrets, NetworkPolicies, ServiceAccounts, LimitRanges, HPAs, PDB e RBAC de self-healing dos três serviços. Cada serviço tem seu próprio namespace (`solidarytech-ngo`, `solidarytech-donation` e `solidarytech-volunteer`).
- `eso`: a ligação do External Secrets com o AWS Secrets Manager (`ClusterSecretStore/aws-secretstore`).
- `helm`: External Secrets, Ingress Nginx, Metrics Server, kube-prometheus-stack, Loki, OTel Collector e Velero.
- `observability`: regras de SLI/SLO e error budget, alertas, dashboards do Grafana e secrets da observabilidade.
- `backup`: agendamentos do Velero (`solidarytech-donation-hourly` com retenção de 7 dias e `solidarytech-daily-full` com retenção de 30 dias).
- `migrations`: scripts SQL de inicialização dos bancos (`ngo.sql` e `donation.sql`).

## Rotas do Ingress

```text
/ngos       -> ngo-service (solidarytech-ngo:8081)
/donations  -> donation-service (solidarytech-donation:8082) [Hot Path]
/volunteers -> volunteer-service (solidarytech-volunteer:8083)
```

## SRE e FinOps

- `donation-service` (Go, Hot Path): 2 réplicas mínimas, `PDB minAvailable: 1`, HPA 2–10 (CPU 60%), requests `100m/64Mi` e limits `500m/128Mi`, RBAC de `self-healing` e SLOs de disponibilidade (`99.9%`) e latência `<= 300ms` (`99.0%`).
- `ngo-service` e `volunteer-service` (Python/Flask): 1 réplica mínima, HPA 1–4 (CPU 70%), requests `100m/128Mi` e limits `300m/256Mi`.

## Comandos úteis

```bash
kubectl get applications -n argocd-prod
kubectl get pods -A
kubectl get externalsecrets -A
kubectl get schedules -n velero
kubectl get prometheusrules -n monitoring
```

ArgoCD (usuário `admin`):

```bash
kubectl -n argocd-prod get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d
kubectl port-forward -n argocd-prod $(kubectl get svc -n argocd-prod -l app.kubernetes.io/component=server -o name) 8080:443
```
