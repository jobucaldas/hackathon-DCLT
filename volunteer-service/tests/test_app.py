import os
import unittest
from unittest.mock import MagicMock, patch

import app as volunteer_app


class VolunteerServiceTestCase(unittest.TestCase):
    def setUp(self):
        volunteer_app.app.testing = True
        volunteer_app.table = None
        self.client = volunteer_app.app.test_client()

    def test_health(self):
        res = self.client.get("/health")
        self.assertEqual(res.status_code, 200)
        self.assertEqual(res.get_json(), {"status": "ok", "service": "volunteer-service"})

    def test_ready_success(self):
        mock_table = MagicMock()
        with patch.object(volunteer_app, "get_table", return_value=mock_table):
            res = self.client.get("/ready")

        self.assertEqual(res.status_code, 200)
        self.assertEqual(res.get_json(), {"status": "ready", "service": "volunteer-service"})
        mock_table.load.assert_called_once()

    def test_ready_unavailable(self):
        mock_table = MagicMock()
        mock_table.load.side_effect = RuntimeError("dynamodb unreachable")
        with patch.object(volunteer_app, "get_table", return_value=mock_table):
            res = self.client.get("/ready")

        self.assertEqual(res.status_code, 503)
        self.assertEqual(res.get_json(), {"status": "unavailable", "service": "volunteer-service"})

    def test_init_table_with_endpoint_url(self):
        mock_resource = MagicMock()
        env = {
            "AWS_REGION": "us-east-1",
            "AWS_DYNAMODB_TABLE": "SolidaryTechVolunteers",
            "AWS_ENDPOINT_URL": "http://localhost:8000",
        }
        with patch.dict(os.environ, env, clear=False):
            with patch.object(volunteer_app.boto3, "resource", return_value=mock_resource) as mock_boto:
                volunteer_app.init_table()

        mock_boto.assert_called_once_with(
            "dynamodb",
            region_name="us-east-1",
            endpoint_url="http://localhost:8000",
        )
        mock_resource.Table.assert_called_once_with("SolidaryTechVolunteers")

    def test_register_volunteer_missing_fields(self):
        res = self.client.post("/volunteers", json={"name": "Ana"})
        self.assertEqual(res.status_code, 400)

    def test_register_volunteer_invalid_ngo_id(self):
        res = self.client.post(
            "/volunteers",
            json={"name": "Ana", "email": "ana@example.org", "ngo_id": "abc"},
        )
        self.assertEqual(res.status_code, 400)

    def test_register_volunteer_success(self):
        mock_table = MagicMock()
        with patch.object(volunteer_app, "get_table", return_value=mock_table):
            res = self.client.post(
                "/volunteers",
                json={"name": "Ana", "email": "ana@example.org", "ngo_id": 1},
            )

        self.assertEqual(res.status_code, 201)
        data = res.get_json()
        self.assertEqual(data["name"], "Ana")
        self.assertEqual(data["email"], "ana@example.org")
        self.assertEqual(data["ngo_id"], 1)
        self.assertIn("volunteer_id", data)
        mock_table.put_item.assert_called_once()

    def test_get_volunteers_scan_default(self):
        mock_table = MagicMock()
        mock_table.scan.return_value = {"Items": [{"volunteer_id": "1", "ngo_id": 1}]}
        with patch.dict(os.environ, {"USE_DYNAMODB_GSI": "false"}, clear=False):
            with patch.object(volunteer_app, "get_table", return_value=mock_table):
                res = self.client.get("/volunteers/1")

        self.assertEqual(res.status_code, 200)
        self.assertEqual(len(res.get_json()), 1)
        mock_table.scan.assert_called_once()
        mock_table.query.assert_not_called()

    def test_get_volunteers_gsi_query(self):
        mock_table = MagicMock()
        mock_table.query.return_value = {"Items": [{"volunteer_id": "2", "ngo_id": 1}]}
        with patch.dict(os.environ, {"USE_DYNAMODB_GSI": "true"}, clear=False):
            with patch.object(volunteer_app, "get_table", return_value=mock_table):
                res = self.client.get("/volunteers/1")

        self.assertEqual(res.status_code, 200)
        self.assertEqual(len(res.get_json()), 1)
        mock_table.query.assert_called_once()
        mock_table.scan.assert_not_called()

    def test_get_volunteers_gsi_fallback_to_scan(self):
        mock_table = MagicMock()
        mock_table.query.side_effect = RuntimeError("index missing")
        mock_table.scan.return_value = {"Items": [{"volunteer_id": "3", "ngo_id": 1}]}
        with patch.dict(os.environ, {"USE_DYNAMODB_GSI": "true"}, clear=False):
            with patch.object(volunteer_app, "get_table", return_value=mock_table):
                res = self.client.get("/volunteers/1")

        self.assertEqual(res.status_code, 200)
        self.assertEqual(len(res.get_json()), 1)
        mock_table.query.assert_called_once()
        mock_table.scan.assert_called_once()


if __name__ == "__main__":
    unittest.main()
