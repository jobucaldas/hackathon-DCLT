output "policy_id" {
  value = module.aiops_newrelic.policy_id
}

output "latency_condition_id" {
  value = module.aiops_newrelic.latency_condition_id
}

output "error_rate_condition_id" {
  value = module.aiops_newrelic.error_rate_condition_id
}

output "slo_burn_condition_id" {
  value = module.aiops_newrelic.slo_burn_condition_id
}

output "workflow_id" {
  value = module.aiops_newrelic.workflow_id
}
