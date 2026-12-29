variable "aws_region" {
  description = "AWS region for this environment."
  type        = string
}

variable "project_name" {
  description = "Prefix used for AWS resource names."
  type        = string
}

variable "environment" {
  description = "Environment name used in resource names."
  type        = string
}

variable "finops_tags" {
  description = "Mandatory FinOps cost-allocation tags applied via AWS provider default_tags."
  type = object({
    project     = string
    environment = string
    cost_center = string
  })
  default = {
    project     = "SolidaryTech"
    environment = "Production"
    cost_center = "NGO-Core"
  }

  validation {
    condition = (
      length(trimspace(var.finops_tags.project)) > 0 &&
      length(trimspace(var.finops_tags.environment)) > 0 &&
      length(trimspace(var.finops_tags.cost_center)) > 0
    )
    error_message = "finops_tags.project, finops_tags.environment, and finops_tags.cost_center must be non-empty strings."
  }
}

variable "apps" {
  description = "Applications deployed in this environment and their optional PostgreSQL database."
  type = map(object({
    database_name = optional(string)
  }))
}

variable "app_service_accounts" {
  description = "Kubernetes service accounts allowed to assume the shared application IAM role."
  type        = set(string)
  default     = []
}

variable "velero_backup_bucket_name" {
  description = "S3 bucket name for Velero cross-region DR backups."
  type        = string
  default     = "solidarytech-velero-dr-backups"
}

variable "vpc_cidr" {
  type = string
}

variable "public_subnet_cidrs" {
  type = list(string)
}

variable "private_subnet_cidrs" {
  type = list(string)
}

variable "single_nat_gateway" {
  description = "When true, use a single NAT Gateway for FinOps optimization (default false in prod, true in dr)."
  type        = bool
  default     = false
}

variable "db_username" {
  type = string

  validation {
    condition     = can(regex("^[a-zA-Z][a-zA-Z0-9_]+$", var.db_username))
    error_message = "db_username: letters, numbers, underscore only, start with letter (RDS rule, no hyphens)."
  }
}

variable "rds_instance_class" {
  type = string
}

variable "rds_allocated_storage_gb" {
  type = number
}

variable "multi_az" {
  description = "Enable Multi-AZ for RDS PostgreSQL instances."
  type        = bool
  default     = false
}

variable "dynamodb_table_name" {
  type = string
}

variable "eks_node_instance_types" {
  type = list(string)
}

variable "eks_desired_nodes" {
  type = number
}

variable "eks_min_nodes" {
  type = number
}

variable "eks_max_nodes" {
  type = number
}

variable "monthly_budget_usd" {
  description = "Monthly FinOps AWS cost budget limit in USD."
  type        = number
  default     = 250
}

variable "budget_notification_emails" {
  description = "Email addresses notified when FinOps budget thresholds are reached."
  type        = list(string)
  default     = ["finops@solidarytech.org"]
}
