import unittest
from unittest.mock import patch

import cleanup_eks_load_balancers as cleanup


class CleanupTests(unittest.TestCase):
    def invoke(self, handler, environment="prod", region="us-east-1"):
        with patch.object(cleanup, "run", side_effect=handler), patch(
            "sys.argv", ["cleanup", "--environment", environment, "--region", region]
        ):
            cleanup.main()

    def test_tag_scope_requires_both_cluster_and_exact_service(self):
        cluster = {"Key": "kubernetes.io/cluster/solidarytech-prod-eks", "Value": "owned"}
        service = {"Key": "kubernetes.io/service-name", "Value": "ingress-nginx/ingress-nginx-controller"}
        self.assertTrue(cleanup.owned([cluster, service], "solidarytech-prod-eks"))
        self.assertFalse(cleanup.owned([cluster], "solidarytech-prod-eks"))
        self.assertFalse(cleanup.owned([service], "solidarytech-prod-eks"))
        self.assertFalse(cleanup.owned([cluster, service], "another-cluster"))

    def test_empty_state_makes_no_aws_calls(self):
        calls = []

        def handler(command):
            calls.append(command)
            return {}

        self.invoke(handler)
        self.assertEqual(calls, [["terraform", "show", "-json"]])

    def state(self):
        return {"values": {"root_module": {"child_modules": [{"resources": [{
            "address": "module.vpc.aws_vpc.main", "values": {"id": "vpc-project"}
        }]}]}}}

    def test_wrong_vpc_tag_stops_before_any_deletion(self):
        def handler(command):
            if command[0] == "terraform":
                return self.state()
            if command[1:3] == ["ec2", "describe-vpcs"]:
                return {"Vpcs": [{"Tags": [{"Key": "Name", "Value": "other-vpc"}]}]}
            self.fail(f"Unexpected command: {command}")

        with self.assertRaisesRegex(RuntimeError, "VPC Name tag"):
            self.invoke(handler)

    def test_eks_access_denied_is_not_treated_as_missing(self):
        def handler(command):
            if command[0] == "terraform":
                return self.state()
            if command[1:3] == ["ec2", "describe-vpcs"]:
                return {"Vpcs": [{"Tags": [{"Key": "Name", "Value": "solidarytech-prod-vpc"}]}]}
            if command[1:3] == ["eks", "describe-cluster"]:
                raise RuntimeError("AccessDeniedException")
            self.fail(f"Unexpected command: {command}")

        with self.assertRaisesRegex(RuntimeError, "AccessDenied"):
            self.invoke(handler)

    def test_partial_destroy_deletes_only_owned_lb_in_state_vpc(self):
        deleted = []

        def handler(command):
            if command[0] == "terraform":
                return self.state()
            service, action = command[1:3]
            if action == "describe-vpcs":
                return {"Vpcs": [{"Tags": [{"Key": "Name", "Value": "solidarytech-prod-vpc"}]}]}
            if action == "describe-cluster":
                raise RuntimeError("ResourceNotFoundException")
            if action == "describe-load-balancers":
                if "--load-balancer-names" in command:
                    raise RuntimeError("LoadBalancerNotFound")
                if service == "elbv2":
                    return {"LoadBalancers": []}
                return {"LoadBalancerDescriptions": [
                    {"LoadBalancerName": "owned", "VPCId": "vpc-project"},
                    {"LoadBalancerName": "unrelated", "VPCId": "vpc-project"},
                    {"LoadBalancerName": "other-vpc", "VPCId": "vpc-other"}]}
            if action == "describe-tags":
                tags = []
                if command[4] == "owned":
                    tags = [{"Key": "kubernetes.io/cluster/solidarytech-prod-eks", "Value": "owned"},
                            {"Key": "kubernetes.io/service-name", "Value": "ingress-nginx/ingress-nginx-controller"}]
                return {"TagDescriptions": [{"Tags": tags}]}
            if action == "delete-load-balancer":
                deleted.append(command[4])
                return {}
            self.fail(f"Unexpected command: {command}")

        self.invoke(handler)
        self.assertEqual(deleted, ["owned"])

    def test_dr_environment_uses_dr_vpc_and_cluster(self):
        deleted = []

        def handler(command):
            if command[0] == "terraform":
                return self.state()
            service, action = command[1:3]
            if action == "describe-vpcs":
                return {"Vpcs": [{"Tags": [{"Key": "Name", "Value": "solidarytech-dr-vpc"}]}]}
            if action == "describe-cluster":
                raise RuntimeError("ResourceNotFoundException")
            if action == "describe-load-balancers":
                if "--load-balancer-names" in command:
                    raise RuntimeError("LoadBalancerNotFound")
                if service == "elbv2":
                    return {"LoadBalancers": []}
                return {"LoadBalancerDescriptions": [
                    {"LoadBalancerName": "dr-owned", "VPCId": "vpc-project"}]}
            if action == "describe-tags":
                return {"TagDescriptions": [{"Tags": [
                    {"Key": "kubernetes.io/cluster/solidarytech-dr-eks", "Value": "owned"},
                    {"Key": "kubernetes.io/service-name", "Value": "ingress-nginx/ingress-nginx-controller"}]}]}
            if action == "delete-load-balancer":
                deleted.append(command[4])
                return {}
            self.fail(f"Unexpected command: {command}")

        self.invoke(handler, environment="dr", region="us-west-2")
        self.assertEqual(deleted, ["dr-owned"])


if __name__ == "__main__":
    unittest.main()
