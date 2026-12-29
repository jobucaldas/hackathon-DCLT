variable "project_name" {
  type = string
}

variable "environment" {
  type = string
}

variable "cluster_name" {
  type = string
}

variable "cluster_endpoint" {
  type = string
}

variable "cluster_ca" {
  type = string
}

variable "db_instance_identifier" {
  type = string
}

variable "common_tags" {
  description = "Common FinOps tags applied to self-healing resources."
  type        = map(string)
  default     = {}
}
