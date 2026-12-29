#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
VERSION="${1:-latest}"

SERVICES=(
  "ngo-service"
  "donation-service"
  "volunteer-service"
)

for repo_name in "${SERVICES[@]}"; do
  dir="${SCRIPT_DIR}/${repo_name}"

  if [[ ! -f "${dir}/Dockerfile" ]]; then
    echo "No Dockerfile found in ${dir}, skipping build."
    continue
  fi

  echo "Building Docker image for ${repo_name}"

  ECR_REPO_URI="$(
    aws ecr describe-repositories \
      --repository-names "${repo_name}" \
      --query 'repositories[0].repositoryUri' \
      --output text
  )"

  docker build -t "${ECR_REPO_URI}:${VERSION}" "${dir}"
  docker push "${ECR_REPO_URI}:${VERSION}"
done
