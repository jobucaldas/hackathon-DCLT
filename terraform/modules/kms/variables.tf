variable "project_name" {
  type = string
}

variable "environment" {
  type = string
}

variable "common_tags" {
  description = "Common FinOps tags applied to KMS resources."
  type        = map(string)
  default     = {}
}
