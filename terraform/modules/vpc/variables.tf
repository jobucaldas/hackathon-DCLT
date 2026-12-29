variable "project_name" {
  type = string
}

variable "environment" {
  type = string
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
  description = "When true, provision a single NAT Gateway to reduce DR/non-prod cost."
  type        = bool
  default     = false
}

variable "common_tags" {
  description = "Common FinOps tags applied to VPC resources."
  type        = map(string)
  default     = {}
}
