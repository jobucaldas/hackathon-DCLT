module "aiops_newrelic" {
  source = "../../modules/aiops-newrelic"

  account_id                  = var.newrelic_account_id
  policy_name                 = var.policy_name
  app_name                    = var.app_name
  error_budget_burn_threshold = var.error_budget_burn_threshold
  jsm_webhook_url             = var.jsm_webhook_url
  discord_webhook_url         = var.discord_webhook_url
}
