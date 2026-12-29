variable "project_name" {
  type = string
}

variable "apps" {
  description = "Applications for which ECR repositories are created."
  type        = set(string)
}

variable "kms_key_arn" {
  description = "Optional KMS key ARN for ECR encryption. Defaults to AES256 when null."
  type        = string
  default     = null
}

variable "common_tags" {
  description = "Common FinOps tags applied to ECR repositories."
  type        = map(string)
  default     = {}
}
