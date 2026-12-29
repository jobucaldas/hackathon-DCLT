import os
import sys
import logging
import psycopg2
from psycopg2.extras import RealDictCursor
from psycopg2.pool import SimpleConnectionPool
from flask import Flask, request, jsonify
from dotenv import load_dotenv

logging.basicConfig(level=logging.INFO, format='%(asctime)s - %(levelname)s - %(message)s')
log = logging.getLogger(__name__)

load_dotenv()

app = Flask(__name__)

pool = None


def init_pool():
    global pool
    database_url = os.getenv("DATABASE_URL")
    if not database_url:
        raise RuntimeError("DATABASE_URL não definida.")

    pool = SimpleConnectionPool(1, 10, dsn=database_url)
    log.info("Pool de conexões com o PostgreSQL (ngo-service) inicializado.")
    return pool


def get_pool():
    if pool is None:
        return init_pool()
    return pool


@app.route('/health')
def health():
    return jsonify({"status": "ok", "service": "ngo-service"}), 200


@app.route('/ready')
def ready():
    current_pool = None
    conn = None
    try:
        current_pool = get_pool()
        conn = current_pool.getconn()
        with conn.cursor() as cur:
            cur.execute("SELECT 1")
        return jsonify({"status": "ready", "service": "ngo-service"}), 200
    except Exception as e:
        log.error(f"Erro na verificação de readiness: {e}")
        return jsonify({"status": "unavailable", "service": "ngo-service"}), 503
    finally:
        if conn is not None and current_pool is not None:
            current_pool.putconn(conn)


@app.route('/ngos', methods=['POST'])
def create_ngo():
    data = request.get_json(silent=True)
    if not data or not all(k in data and str(data[k]).strip() for k in ('name', 'email', 'cause', 'city')):
        return jsonify({"error": "Campos obrigatórios ausentes"}), 400

    current_pool = None
    conn = None
    try:
        current_pool = get_pool()
        conn = current_pool.getconn()
        with conn.cursor(cursor_factory=RealDictCursor) as cur:
            cur.execute(
                "INSERT INTO ngos (name, email, cause, city) VALUES (%s, %s, %s, %s) RETURNING *",
                (data['name'], data['email'], data['cause'], data['city'])
            )
            new_ngo = cur.fetchone()
            conn.commit()
            return jsonify(new_ngo), 201
    except psycopg2.IntegrityError:
        if conn is not None:
            conn.rollback()
        return jsonify({"error": "E-mail já cadastrado"}), 409
    except Exception as e:
        if conn is not None:
            conn.rollback()
        log.error(f"Erro ao criar ONG: {e}")
        return jsonify({"error": "Erro interno"}), 500
    finally:
        if conn is not None and current_pool is not None:
            current_pool.putconn(conn)


@app.route('/ngos', methods=['GET'])
def get_ngos():
    current_pool = None
    conn = None
    try:
        current_pool = get_pool()
        conn = current_pool.getconn()
        with conn.cursor(cursor_factory=RealDictCursor) as cur:
            cur.execute("SELECT * FROM ngos ORDER BY id DESC")
            return jsonify(cur.fetchall()), 200
    except Exception as e:
        log.error(f"Erro ao buscar ONGs: {e}")
        return jsonify({"error": "Erro interno"}), 500
    finally:
        if conn is not None and current_pool is not None:
            current_pool.putconn(conn)


if __name__ == '__main__':
    try:
        init_pool()
    except Exception as e:
        log.critical(f"Erro ao conectar ao PostgreSQL: {e}")
        sys.exit(1)

    port = int(os.getenv("PORT", 8081))
    app.run(host='0.0.0.0', port=port)  # nosec B104
