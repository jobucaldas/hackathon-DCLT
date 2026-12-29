variable "bucket_name" {
  description = "S3 bucket name for Velero cross-region Kubernetes backups."
  type        = string
}

variable "kms_key_arn" {
  description = "Optional KMS key ARN for SSE-KMS encryption. Defaults to AES256 when null."
  type        = string
  default     = null
}

variable "transition_standard_ia_days" {
  description = "Days before transitioning backup objects to STANDARD_IA (AWS S3 minimum is 30)."
  type        = number
  default     = 30
}

variable "expiration_days" {
  description = "Days before expiring backup objects."
  type        = number
  default     = 90
}

variable "force_destroy" {
  description = "Allow destroying the bucket even when it contains backups."
  type        = bool
  default     = false
}

variable "common_tags" {
  description = "Common FinOps tags applied to the backup bucket."
  type        = map(string)
  default     = {}
}
