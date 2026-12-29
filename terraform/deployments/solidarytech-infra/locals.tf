locals {
  common_tags = {
    Project     = var.finops_tags.project
    Environment = var.finops_tags.environment
    CostCenter  = var.finops_tags.cost_center
    ManagedBy   = "Terraform"
  }

  databases = {
    for name, app in var.apps : name => {
      identifier = "${var.project_name}-${var.environment}-${name}-db"
      db_name    = app.database_name
    }
    if app.database_name != null
  }
}
