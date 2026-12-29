resource "newrelic_alert_policy" "aiops" {
  name                = var.policy_name
  incident_preference = "PER_CONDITION_AND_TARGET"
}

resource "newrelic_nrql_alert_condition" "donation_latency_anomaly" {
  account_id                     = var.account_id
  policy_id                      = newrelic_alert_policy.aiops.id
  type                           = "baseline"
  baseline_direction             = "UPPER_ONLY"
  name                           = "${var.app_name} - p95 Latency Anomaly"
  description                    = "Predictive baseline anomaly detection for ${var.app_name} p95 latency."
  enabled                        = true
  violation_time_limit_seconds   = 259200
  fill_option                    = "none"
  aggregation_window             = 60
  aggregation_method             = "event_flow"
  aggregation_delay              = 120
  slide_by                       = 30

  nrql {
    query = "SELECT percentile(duration, 95) FROM Transaction WHERE appName = '${var.app_name}'"
  }

  critical {
    operator              = "above"
    threshold             = 3
    threshold_duration    = 300
    threshold_occurrences = "all"
  }

  warning {
    operator              = "above"
    threshold             = 2
    threshold_duration    = 300
    threshold_occurrences = "all"
  }
}

resource "newrelic_nrql_alert_condition" "donation_error_rate_anomaly" {
  account_id                     = var.account_id
  policy_id                      = newrelic_alert_policy.aiops.id
  type                           = "baseline"
  baseline_direction             = "UPPER_ONLY"
  name                           = "${var.app_name} - Error Rate Anomaly"
  description                    = "Predictive baseline anomaly detection for ${var.app_name} error rate."
  enabled                        = true
  violation_time_limit_seconds   = 259200
  fill_option                    = "none"
  aggregation_window             = 60
  aggregation_method             = "event_flow"
  aggregation_delay              = 120

  nrql {
    query = "SELECT percentage(count(*), WHERE error IS true) FROM Transaction WHERE appName = '${var.app_name}'"
  }

  critical {
    operator              = "above"
    threshold             = 3
    threshold_duration    = 300
    threshold_occurrences = "all"
  }

  warning {
    operator              = "above"
    threshold             = 2
    threshold_duration    = 300
    threshold_occurrences = "all"
  }
}

resource "newrelic_nrql_alert_condition" "donation_slo_burn" {
  account_id                   = var.account_id
  policy_id                    = newrelic_alert_policy.aiops.id
  type                         = "static"
  name                         = "${var.app_name} - SLO Availability Fast Burn"
  description                  = "Static SLO fast-burn condition when ${var.app_name} error rate breaches threshold."
  enabled                      = true
  violation_time_limit_seconds = 259200
  fill_option                  = "static"
  fill_value                   = 0
  aggregation_window           = 60
  aggregation_method           = "event_flow"
  aggregation_delay            = 120

  nrql {
    query = "SELECT percentage(count(*), WHERE error IS true) FROM Transaction WHERE appName = '${var.app_name}'"
  }

  critical {
    operator              = "above"
    threshold             = var.error_budget_burn_threshold
    threshold_duration    = 300
    threshold_occurrences = "all"
  }

  warning {
    operator              = "above"
    threshold             = var.error_budget_burn_threshold / 2
    threshold_duration    = 300
    threshold_occurrences = "all"
  }
}

resource "newrelic_notification_destination" "jsm" {
  count      = var.jsm_webhook_url != null ? 1 : 0
  account_id = var.account_id
  name       = "SolidaryTech - JSM Webhook"
  type       = "WEBHOOK"

  property {
    key   = "url"
    value = var.jsm_webhook_url
  }
}

resource "newrelic_notification_channel" "jsm" {
  count          = var.jsm_webhook_url != null ? 1 : 0
  account_id     = var.account_id
  name           = "SolidaryTech - JSM Channel"
  type           = "WEBHOOK"
  destination_id = newrelic_notification_destination.jsm[0].id
  product        = "IINT"

  property {
    key   = "payload"
    label = "Payload Template"
    value = jsonencode({
      title       = "{{ json accumulations.conditionName }}"
      priority    = "{{ json priority }}"
      state       = "{{ json state }}"
      service     = var.app_name
      description = "{{ json accumulations.conditionDescription }}"
      issueUrl    = "{{ json issuePageUrl }}"
    })
  }
}

resource "newrelic_notification_destination" "discord" {
  count      = var.discord_webhook_url != null ? 1 : 0
  account_id = var.account_id
  name       = "SolidaryTech - Discord Webhook"
  type       = "WEBHOOK"

  property {
    key   = "url"
    value = var.discord_webhook_url
  }
}

resource "newrelic_notification_channel" "discord" {
  count          = var.discord_webhook_url != null ? 1 : 0
  account_id     = var.account_id
  name           = "SolidaryTech - Discord Channel"
  type           = "WEBHOOK"
  destination_id = newrelic_notification_destination.discord[0].id
  product        = "IINT"

  property {
    key   = "payload"
    label = "Payload Template"
    value = jsonencode({
      content = "**[{{ priority }}] {{ state }}** - {{ accumulations.conditionName }} (`${var.app_name}`)\n{{ issuePageUrl }}"
    })
  }
}

resource "newrelic_workflow" "aiops" {
  count                 = (var.jsm_webhook_url != null || var.discord_webhook_url != null) ? 1 : 0
  name                  = "SolidaryTech - AIOps Incident Routing"
  muting_rules_handling = "NOTIFY_ALL_ISSUES"

  issues_filter {
    name = "solidarytech-aiops-policy"
    type = "FILTER"

    predicate {
      attribute = "labels.policyIds"
      operator  = "EXACTLY_MATCHES"
      values    = [tostring(newrelic_alert_policy.aiops.id)]
    }
  }

  dynamic "destination" {
    for_each = concat(
      newrelic_notification_channel.jsm[*].id,
      newrelic_notification_channel.discord[*].id
    )
    content {
      channel_id = destination.value
    }
  }
}
