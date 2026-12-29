variable "project_name" {
  type = string
}

variable "environment" {
  type = string
}

variable "monthly_budget_usd" {
  description = "Monthly AWS cost budget limit in USD."
  type        = number
  default     = 250
}

variable "project_tag_value" {
  description = "Value of the Project cost-allocation tag filtered by this budget."
  type        = string
  default     = "SolidaryTech"
}

variable "notification_emails" {
  description = "Email addresses notified when budget thresholds are breached."
  type        = list(string)
  default     = ["finops@solidarytech.org"]
}

variable "notification_sns_topic_arns" {
  description = "Optional SNS topic ARNs notified when budget thresholds are breached."
  type        = list(string)
  default     = []
}

variable "common_tags" {
  description = "Common FinOps tags applied to the budget."
  type        = map(string)
  default     = {}
}
