output "app_secret_arns" {
  value = {
    for name, secret in aws_secretsmanager_secret.app : name => secret.arn
  }
}

output "rds_endpoints" {
  value = module.rds.rds_endpoints
}

output "rds_master_secret_arns" {
  description = "RDS-managed master user secrets (auto-rotated by AWS)."
  value       = module.rds.master_secret_arns
}

output "sqs_queue_url" {
  value = module.sqs.sqs_queue_url
}

output "sqs_dlq_url" {
  value = module.sqs.dlq_url
}

output "dynamodb_table_name" {
  value = module.dynamodb.dynamodb_table_name
}

output "eks_cluster_name" {
  value = module.eks.eks_cluster_name
}

output "app_pods_role_arn" {
  value = module.eks.app_pods_role_arn
}

output "external_secrets_role_arn" {
  value = module.eks.external_secrets_role_arn
}

output "velero_role_arn" {
  value = module.eks.velero_role_arn
}

output "finops_budget_name" {
  value = module.finops_budget.budget_name
}

output "s3_vpc_endpoint_id" {
  value = module.vpc.s3_vpc_endpoint_id
}

output "dynamodb_vpc_endpoint_id" {
  value = module.vpc.dynamodb_vpc_endpoint_id
}

output "update_kubeconfig_command" {
  value = module.eks.update_kubeconfig_command
}
