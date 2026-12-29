variable "project_name" {
  type = string
}

variable "environment" {
  type = string
}

variable "kms_key_arn" {
  type = string
}

variable "max_receive_count" {
  description = "Number of delivery attempts before moving a message to the DLQ."
  type        = number
  default     = 3
}

variable "common_tags" {
  description = "Common FinOps tags applied to SQS queues."
  type        = map(string)
  default     = {}
}
