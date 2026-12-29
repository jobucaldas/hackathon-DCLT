#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
INFRA_DIR="${REPO_ROOT}/terraform/deployments/solidarytech-infra"
APP_DIR="${REPO_ROOT}/terraform/deployments/solidarytech-app"

DR_REGION="${DR_REGION:-us-west-2}"
DR_CLUSTER="${DR_CLUSTER:-solidarytech-dr-eks}"
INFRA_STATE_KEY="${INFRA_STATE_KEY:-solidarytech/infra/dr/terraform.tfstate}"
APP_STATE_KEY="${APP_STATE_KEY:-solidarytech/app/dr/terraform.tfstate}"
RUN_VELERO_RESTORE="${RUN_VELERO_RESTORE:-false}"
BACKUP_NAME="${BACKUP_NAME:-}"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --restore)
      RUN_VELERO_RESTORE="true"
      shift
      ;;
    --backup-name)
      BACKUP_NAME="${2:?--backup-name requires a value}"
      shift 2
      ;;
    *)
      echo "Unknown option: $1" >&2
      echo "Usage: $0 [--restore] [--backup-name <name>]" >&2
      exit 1
      ;;
  esac
done

echo "==> [1/4] Provisioning Warm Standby DR infrastructure (${DR_REGION})..."
terraform -chdir="${INFRA_DIR}" init -reconfigure -backend-config="key=${INFRA_STATE_KEY}"
terraform -chdir="${INFRA_DIR}" apply -auto-approve -var-file="dr.tfvars"

echo "==> [2/4] Updating kubeconfig for ${DR_CLUSTER} (${DR_REGION})..."
aws eks update-kubeconfig --region "${DR_REGION}" --name "${DR_CLUSTER}"

echo "==> [3/4] Deploying ArgoCD applications and self-healing to DR..."
terraform -chdir="${APP_DIR}" init -reconfigure -backend-config="key=${APP_STATE_KEY}"
terraform -chdir="${APP_DIR}" apply -auto-approve -var-file="dr.tfvars"

echo "==> [4/4] Velero cross-region restore"
if [[ -n "${BACKUP_NAME}" ]]; then
  RESTORE_CMD="velero restore create dr-failover-$(date +%Y%m%d%H%M%S) --from-backup ${BACKUP_NAME} --wait"
else
  RESTORE_CMD="velero restore create dr-failover-\$(date +%Y%m%d%H%M%S) --from-backup <LATEST_BACKUP_NAME> --wait"
fi

if [[ "${RUN_VELERO_RESTORE}" == "true" ]]; then
  if [[ -z "${BACKUP_NAME}" ]]; then
    BACKUP_NAME="$(velero backup get -o jsonpath='{.items[-1].metadata.name}' 2>/dev/null || true)"
  fi
  if [[ -z "${BACKUP_NAME}" ]]; then
    echo "No Velero backup found. Specify one with --backup-name <name>." >&2
    exit 1
  fi
  echo "Running: velero restore create dr-failover-$(date +%Y%m%d%H%M%S) --from-backup ${BACKUP_NAME} --wait"
  velero restore create "dr-failover-$(date +%Y%m%d%H%M%S)" --from-backup "${BACKUP_NAME}" --wait
else
  echo "Run the following command once Velero is synced to restore workloads and volumes:"
  echo "  ${RESTORE_CMD}"
fi
