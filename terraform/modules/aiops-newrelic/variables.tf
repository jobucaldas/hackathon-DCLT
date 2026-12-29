variable "account_id" {
  description = "New Relic Account ID."
  type        = number
}

variable "policy_name" {
  description = "Name of the New Relic AIOps alert policy."
  type        = string
  default     = "SolidaryTech - AIOps Predictive"
}

variable "app_name" {
  description = "Application/entity name monitored in New Relic."
  type        = string
  default     = "donation-service"
}

variable "error_budget_burn_threshold" {
  description = "Static error rate percentage threshold for SLO fast-burn alerting."
  type        = number
  default     = 2.0
}

variable "jsm_webhook_url" {
  description = "Optional Jira Service Management incoming webhook URL."
  type        = string
  default     = null
  sensitive   = true
}

variable "discord_webhook_url" {
  description = "Optional Discord incoming webhook URL."
  type        = string
  default     = null
  sensitive   = true
}
