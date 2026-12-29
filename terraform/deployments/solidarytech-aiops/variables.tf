variable "newrelic_account_id" {
  description = "New Relic Account ID."
  type        = number
}

variable "newrelic_api_key" {
  description = "New Relic User API key (set via TF_VAR_newrelic_api_key)."
  type        = string
  sensitive   = true
}

variable "newrelic_region" {
  description = "New Relic datacenter region (US or EU)."
  type        = string
  default     = "US"
}

variable "policy_name" {
  type    = string
  default = "SolidaryTech - AIOps Predictive"
}

variable "app_name" {
  type    = string
  default = "donation-service"
}

variable "error_budget_burn_threshold" {
  type    = number
  default = 2.0
}

variable "jsm_webhook_url" {
  type      = string
  default   = null
  sensitive = true
}

variable "discord_webhook_url" {
  type      = string
  default   = null
  sensitive = true
}
