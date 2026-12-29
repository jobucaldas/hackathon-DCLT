variable "project_name" {
  type = string
}

variable "environment" {
  type = string
}

variable "table_name" {
  type    = string
  default = "SolidaryTechVolunteers"
}

variable "kms_key_arn" {
  type = string
}

variable "common_tags" {
  description = "Common FinOps tags applied to the DynamoDB table."
  type        = map(string)
  default     = {}
}
