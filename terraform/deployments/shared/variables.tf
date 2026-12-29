variable "project_name" {
  type    = string
  default = "solidarytech"
}

variable "bucket_name" {
  description = "R2 bucket for terraform states"
  type        = string
  default     = "solidarytech-tfstate"
}

variable "cloudflare_account_id" {
  description = "Cloudflare account ID for terraform state R2"
  type        = string
  default     = "073e8b789fdafd36000d32aaba9757b0"
}

variable "location" {
  description = "R2 terraform state bucket jurisdiction (WNAM, ENAM, WEUR, EEUR, APAC, OC)"
  type        = string
  default     = "ENAM"
}

variable "environments" {
  description = "Environments where states will be kept"
  type        = set(string)
  default     = ["shared", "prod", "dr"]
}

variable "aws_region" {
  type    = string
  default = "us-east-1"
}

variable "dr_aws_region" {
  description = "AWS region for the Velero cross-region DR backup bucket."
  type        = string
  default     = "us-west-2"
}

variable "velero_backup_bucket_name" {
  description = "S3 bucket name for Velero cross-region Kubernetes backups."
  type        = string
  default     = "solidarytech-velero-dr-backups"
}

variable "apps" {
  description = "Shared ECR repos used by every environment."
  type        = set(string)
  default     = ["ngo-service", "donation-service", "volunteer-service"]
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
