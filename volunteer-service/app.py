import os
import sys
import uuid
import time
import logging
import boto3
from boto3.dynamodb.conditions import Attr, Key
from flask import Flask, request, jsonify
from dotenv import load_dotenv

logging.basicConfig(level=logging.INFO, format='%(asctime)s - %(levelname)s - %(message)s')
log = logging.getLogger(__name__)

load_dotenv()

app = Flask(__name__)

table = None


def init_table():
    global table
    aws_region = os.getenv("AWS_REGION", "us-east-1")
    dynamodb_table = os.getenv("AWS_DYNAMODB_TABLE")
    endpoint_url = os.getenv("AWS_ENDPOINT_URL") or None

    if not dynamodb_table:
        raise RuntimeError("AWS_DYNAMODB_TABLE não definida.")

    dynamodb = boto3.resource("dynamodb", region_name=aws_region, endpoint_url=endpoint_url)
    table = dynamodb.Table(dynamodb_table)
    log.info(f"Conectado à tabela DynamoDB: {dynamodb_table}")
    return table


def get_table():
    if table is None:
        return init_table()
    return table


@app.route('/health')
def health():
    return jsonify({"status": "ok", "service": "volunteer-service"}), 200


@app.route('/ready')
def ready():
    try:
        current_table = get_table()
        current_table.load()
        return jsonify({"status": "ready", "service": "volunteer-service"}), 200
    except Exception as e:
        log.error(f"Erro na verificação de readiness: {e}")
        return jsonify({"status": "unavailable", "service": "volunteer-service"}), 503


@app.route('/volunteers', methods=['POST'])
def register_volunteer():
    data = request.get_json(silent=True)
    if (
        not data
        or not all(k in data for k in ('name', 'email', 'ngo_id'))
        or not str(data['name']).strip()
        or not str(data['email']).strip()
    ):
        return jsonify({"error": "Campos obrigatórios ausentes"}), 400

    try:
        ngo_id = int(data['ngo_id'])
        if ngo_id <= 0:
            raise ValueError("ngo_id deve ser positivo")
    except (ValueError, TypeError):
        return jsonify({"error": "ngo_id inválido"}), 400

    volunteer_id = str(uuid.uuid4())
    item = {
        'volunteer_id': volunteer_id,
        'name': data['name'],
        'email': data['email'],
        'ngo_id': ngo_id,
        'registered_at': str(int(time.time()))
    }

    try:
        current_table = get_table()
        current_table.put_item(Item=item)
        return jsonify(item), 201
    except Exception as e:
        log.error(f"Erro ao salvar voluntário no DynamoDB: {e}")
        return jsonify({"error": "Erro interno ao processar dados"}), 500


@app.route('/volunteers/<int:ngo_id>', methods=['GET'])
def get_volunteers_by_ngo(ngo_id):
    try:
        current_table = get_table()
        use_gsi = os.getenv("USE_DYNAMODB_GSI", "false").lower() == "true"
        if use_gsi:
            try:
                response = current_table.query(
                    IndexName="ngo_id-index",
                    KeyConditionExpression=Key('ngo_id').eq(ngo_id)
                )
                return jsonify(response.get('Items', [])), 200
            except Exception as gsi_err:
                log.warning(f"Falha ao consultar GSI ngo_id-index, usando scan como fallback: {gsi_err}")

        response = current_table.scan(
            FilterExpression=Attr('ngo_id').eq(ngo_id)
        )
        return jsonify(response.get('Items', [])), 200
    except Exception as e:
        log.error(f"Erro ao buscar dados no DynamoDB: {e}")
        return jsonify({"error": "Erro interno"}), 500


if __name__ == '__main__':
    try:
        init_table()
    except Exception as e:
        log.critical(f"Falha ao conectar no DynamoDB: {e}")
        sys.exit(1)

    port = int(os.getenv("PORT", 8083))
    app.run(host='0.0.0.0', port=port)  # nosec B104
