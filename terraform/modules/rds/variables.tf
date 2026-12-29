variable "project_name" {
  type = string
}

variable "environment" {
  type = string
}

variable "private_subnet_ids" {
  type = list(string)
}

variable "data_security_group_id" {
  type = string
}

variable "databases" {
  description = "Databases required by applications in this environment."
  type = map(object({
    identifier = string
    db_name    = string
  }))
}

variable "db_username" {
  type = string
}

variable "rds_instance_class" {
  type = string
}

variable "rds_allocated_storage_gb" {
  type = number
}

variable "kms_key_arn" {
  type = string
}

variable "multi_az" {
  description = "Enable Multi-AZ deployment for RDS instances."
  type        = bool
  default     = false
}

variable "common_tags" {
  description = "Common FinOps tags applied to RDS resources."
  type        = map(string)
  default     = {}
}
