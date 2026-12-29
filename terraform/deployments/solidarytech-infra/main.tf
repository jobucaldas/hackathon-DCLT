module "vpc" {
  source = "../../modules/vpc"

  project_name         = var.project_name
  environment          = var.environment
  vpc_cidr             = var.vpc_cidr
  public_subnet_cidrs  = var.public_subnet_cidrs
  private_subnet_cidrs = var.private_subnet_cidrs
  single_nat_gateway   = var.single_nat_gateway
  common_tags          = local.common_tags
}

module "kms" {
  source = "../../modules/kms"

  project_name = var.project_name
  environment  = var.environment
  common_tags  = local.common_tags
}

module "sqs" {
  source = "../../modules/sqs"

  project_name = var.project_name
  environment  = var.environment
  kms_key_arn  = module.kms.kms_key_arn
  common_tags  = local.common_tags
}

module "dynamodb" {
  source = "../../modules/dynamodb"

  project_name = var.project_name
  environment  = var.environment
  table_name   = var.dynamodb_table_name
  kms_key_arn  = module.kms.kms_key_arn
  common_tags  = local.common_tags
}

module "eks" {
  source = "../../modules/eks"

  project_name             = var.project_name
  environment              = var.environment
  aws_region               = var.aws_region
  kms_key_arn              = module.kms.kms_key_arn
  private_subnet_ids       = module.vpc.private_subnet_ids
  sqs_queue_arn            = module.sqs.queue_arn
  dynamodb_table_arn       = module.dynamodb.table_arn
  velero_backup_bucket_arn = "arn:aws:s3:::${var.velero_backup_bucket_name}"
  eks_node_instance_types  = var.eks_node_instance_types
  eks_desired_nodes        = var.eks_desired_nodes
  eks_min_nodes            = var.eks_min_nodes
  eks_max_nodes            = var.eks_max_nodes
  app_service_accounts     = var.app_service_accounts
  common_tags              = local.common_tags
}

module "rds" {
  source = "../../modules/rds"

  project_name             = var.project_name
  environment              = var.environment
  private_subnet_ids       = module.vpc.private_subnet_ids
  data_security_group_id   = module.vpc.data_security_group_id
  databases                = local.databases
  db_username              = var.db_username
  rds_instance_class       = var.rds_instance_class
  rds_allocated_storage_gb = var.rds_allocated_storage_gb
  multi_az                 = var.multi_az
  kms_key_arn              = module.kms.kms_key_arn
  common_tags              = local.common_tags
}

module "finops_budget" {
  source = "../../modules/finops-budget"

  project_name        = var.project_name
  environment         = var.environment
  monthly_budget_usd  = var.monthly_budget_usd
  project_tag_value   = var.finops_tags.project
  notification_emails = var.budget_notification_emails
  common_tags         = local.common_tags
}

module "argo" {
  source = "../../modules/argo"

  environment = var.environment

  depends_on = [module.eks]
}
