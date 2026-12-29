locals {
  common_tags = {
    Project     = var.finops_tags.project
    Environment = var.finops_tags.environment
    CostCenter  = var.finops_tags.cost_center
    ManagedBy   = "Terraform"
  }

  dr_common_tags = {
    Project     = var.finops_tags.project
    Environment = "DR"
    CostCenter  = var.finops_tags.cost_center
    ManagedBy   = "Terraform"
  }
}

module "r2" {
  source = "../../modules/r2"

  bucket_name           = var.bucket_name
  cloudflare_account_id = var.cloudflare_account_id
  location              = var.location
}

module "ecr" {
  source = "../../modules/ecr"

  project_name = var.project_name
  apps         = var.apps
  common_tags  = local.common_tags
}

module "dr_backup_bucket" {
  source = "../../modules/dr-backup-bucket"

  providers = {
    aws = aws.dr
  }

  bucket_name = var.velero_backup_bucket_name
  common_tags = local.dr_common_tags
}
