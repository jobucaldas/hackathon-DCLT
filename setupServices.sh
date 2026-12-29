#!/usr/bin/env bash
#### Script para configurar e validar os servicos SolidaryTech localmente
set -euo pipefail

cd "$(dirname "$0")"

AWS_REGION="${AWS_REGION:-us-east-1}"
DYNAMODB_ENDPOINT="${DYNAMODB_ENDPOINT:-http://localhost:8000}"
DYNAMODB_TABLE="${DYNAMODB_TABLE:-SolidaryTechVolunteers}"

NGO_URL="${NGO_URL:-http://localhost:8081}"
DONATION_URL="${DONATION_URL:-http://localhost:8082}"
VOLUNTEER_URL="${VOLUNTEER_URL:-http://localhost:8083}"

export AWS_ACCESS_KEY_ID="${AWS_ACCESS_KEY_ID:-local}"
export AWS_SECRET_ACCESS_KEY="${AWS_SECRET_ACCESS_KEY:-local}"

echo "Creating DynamoDB table '${DYNAMODB_TABLE}' with GSI 'ngo_id-index' on ${DYNAMODB_ENDPOINT}..."
if aws dynamodb describe-table \
  --endpoint-url "$DYNAMODB_ENDPOINT" \
  --region "$AWS_REGION" \
  --table-name "$DYNAMODB_TABLE" >/dev/null 2>&1; then
  echo "Table '${DYNAMODB_TABLE}' already exists."
else
  aws dynamodb create-table \
    --endpoint-url "$DYNAMODB_ENDPOINT" \
    --region "$AWS_REGION" \
    --table-name "$DYNAMODB_TABLE" \
    --attribute-definitions \
      AttributeName=volunteer_id,AttributeType=S \
      AttributeName=ngo_id,AttributeType=N \
    --key-schema \
      AttributeName=volunteer_id,KeyType=HASH \
    --global-secondary-indexes '[
      {
        "IndexName": "ngo_id-index",
        "KeySchema": [{"AttributeName": "ngo_id", "KeyType": "HASH"}],
        "Projection": {"ProjectionType": "ALL"}
      }
    ]' \
    --billing-mode PAY_PER_REQUEST >/dev/null
  echo "Table '${DYNAMODB_TABLE}' created."
fi

echo "Checking /health endpoints..."
for svc_url in "$NGO_URL" "$DONATION_URL" "$VOLUNTEER_URL"; do
  echo -n "GET ${svc_url}/health -> "
  curl -sf "${svc_url}/health"
  echo
done

echo "Seeding sample NGO..."
curl -s -X POST "${NGO_URL}/ngos" \
  -H 'Content-Type: application/json' \
  -d '{"name":"Instituto SolidaryTech","email":"contato@solidarytech.org","cause":"Tecnologia Social","city":"Sao Paulo"}' || true
echo

echo "Seeding sample donation..."
curl -s -X POST "${DONATION_URL}/donations" \
  -H 'Content-Type: application/json' \
  -d '{"ngo_id":1,"amount":100.0,"donor_name":"Maria Silva"}' || true
echo

echo "Seeding sample volunteer..."
curl -s -X POST "${VOLUNTEER_URL}/volunteers" \
  -H 'Content-Type: application/json' \
  -d '{"name":"Joao Santos","email":"joao@solidarytech.org","ngo_id":1}' || true
echo

cat <<EOF

Done. Local SolidaryTech environment bootstrapped.

Quick verification commands:
  curl ${NGO_URL}/ngos
  curl ${DONATION_URL}/donations
  curl ${VOLUNTEER_URL}/volunteers/1
EOF
