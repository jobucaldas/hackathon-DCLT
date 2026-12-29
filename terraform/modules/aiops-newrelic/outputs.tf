output "policy_id" {
  value = newrelic_alert_policy.aiops.id
}

output "latency_condition_id" {
  value = newrelic_nrql_alert_condition.donation_latency_anomaly.id
}

output "error_rate_condition_id" {
  value = newrelic_nrql_alert_condition.donation_error_rate_anomaly.id
}

output "slo_burn_condition_id" {
  value = newrelic_nrql_alert_condition.donation_slo_burn.id
}

output "workflow_id" {
  value = try(newrelic_workflow.aiops[0].id, null)
}
