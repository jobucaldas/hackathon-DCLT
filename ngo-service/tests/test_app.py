import unittest
from unittest.mock import MagicMock, patch

import psycopg2

import app as ngo_app


class NgoServiceTestCase(unittest.TestCase):
    def setUp(self):
        ngo_app.app.testing = True
        ngo_app.pool = None
        self.client = ngo_app.app.test_client()

    def _make_mock_pool(self, fetchone_value=None, fetchall_value=None, execute_side_effect=None):
        cursor = MagicMock()
        cursor.fetchone.return_value = fetchone_value
        cursor.fetchall.return_value = fetchall_value if fetchall_value is not None else []
        if execute_side_effect is not None:
            cursor.execute.side_effect = execute_side_effect

        conn = MagicMock()
        conn.cursor.return_value.__enter__.return_value = cursor
        conn.cursor.return_value.__exit__.return_value = False

        mock_pool = MagicMock()
        mock_pool.getconn.return_value = conn
        return mock_pool, conn, cursor

    def test_health(self):
        res = self.client.get("/health")
        self.assertEqual(res.status_code, 200)
        self.assertEqual(res.get_json(), {"status": "ok", "service": "ngo-service"})

    def test_ready_success(self):
        mock_pool, _, cursor = self._make_mock_pool()
        with patch.object(ngo_app, "get_pool", return_value=mock_pool):
            res = self.client.get("/ready")

        self.assertEqual(res.status_code, 200)
        self.assertEqual(res.get_json(), {"status": "ready", "service": "ngo-service"})
        cursor.execute.assert_called_once_with("SELECT 1")
        mock_pool.putconn.assert_called_once()

    def test_ready_unavailable(self):
        with patch.object(ngo_app, "get_pool", side_effect=RuntimeError("db down")):
            res = self.client.get("/ready")

        self.assertEqual(res.status_code, 503)
        self.assertEqual(res.get_json(), {"status": "unavailable", "service": "ngo-service"})

    def test_create_ngo_missing_fields(self):
        res = self.client.post("/ngos", json={"name": "Anjos"})
        self.assertEqual(res.status_code, 400)

    def test_create_ngo_success(self):
        created = {
            "id": 1,
            "name": "Anjos de Patas",
            "email": "contato@anjos.org",
            "cause": "Proteção Animal",
            "city": "Osasco",
        }
        mock_pool, conn, _ = self._make_mock_pool(fetchone_value=created)
        with patch.object(ngo_app, "get_pool", return_value=mock_pool):
            res = self.client.post(
                "/ngos",
                json={
                    "name": "Anjos de Patas",
                    "email": "contato@anjos.org",
                    "cause": "Proteção Animal",
                    "city": "Osasco",
                },
            )

        self.assertEqual(res.status_code, 201)
        self.assertEqual(res.get_json(), created)
        conn.commit.assert_called_once()
        mock_pool.putconn.assert_called_once()

    def test_create_ngo_duplicate_email(self):
        mock_pool, conn, _ = self._make_mock_pool(
            execute_side_effect=psycopg2.IntegrityError("duplicate key")
        )
        with patch.object(ngo_app, "get_pool", return_value=mock_pool):
            res = self.client.post(
                "/ngos",
                json={
                    "name": "Anjos de Patas",
                    "email": "dup@anjos.org",
                    "cause": "Proteção Animal",
                    "city": "Osasco",
                },
            )

        self.assertEqual(res.status_code, 409)
        conn.rollback.assert_called_once()
        mock_pool.putconn.assert_called_once()

    def test_get_ngos(self):
        ngos = [{"id": 1, "name": "Educa Mais"}]
        mock_pool, _, _ = self._make_mock_pool(fetchall_value=ngos)
        with patch.object(ngo_app, "get_pool", return_value=mock_pool):
            res = self.client.get("/ngos")

        self.assertEqual(res.status_code, 200)
        self.assertEqual(res.get_json(), ngos)
        mock_pool.putconn.assert_called_once()


if __name__ == "__main__":
    unittest.main()
