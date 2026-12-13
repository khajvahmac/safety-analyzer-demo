# Copyright 2026 Google LLC
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#      http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

locals {
  staging_endpoints = (var.enable_staging && var.staging_frontend_host != "") ? {
    home = {
      display_name = "Staging Frontend Home (/)"
      path         = "/"
      content      = ""
    }
    healthz = {
      display_name = "Staging Frontend Healthz (/_healthz)"
      path         = "/_healthz"
      content      = "ok"
    }
    cart = {
      display_name = "Staging Frontend Cart (/cart)"
      path         = "/cart"
      content      = ""
    }
  } : {}

  staging_notification_channels = var.enable_staging && var.staging_alert_email != "" ? [
    google_monitoring_notification_channel.staging_email[0].id
  ] : []
}

# Optional email notification channel for staging alerts
resource "google_monitoring_notification_channel" "staging_email" {
  count = var.enable_staging && var.staging_alert_email != "" ? 1 : 0

  project      = var.gcp_project_id
  display_name = "Staging Alerts Email"
  type         = "email"

  labels = {
    email_address = var.staging_alert_email
  }

  depends_on = [
    module.enable_google_apis
  ]
}

# HTTP Uptime Checks for staging frontend endpoints
resource "google_monitoring_uptime_check_config" "staging_endpoints" {
  for_each = local.staging_endpoints

  project      = var.gcp_project_id
  display_name = each.value.display_name
  timeout      = "10s"
  period       = "60s"

  http_check {
    path           = each.value.path
    port           = 80
    use_ssl        = false
    request_method = "GET"

    accepted_response_status_codes {
      status_class = "STATUS_CLASS_2XX"
    }
  }

  dynamic "content_matchers" {
    for_each = each.value.content != "" ? [each.value.content] : []
    content {
      content = content_matchers.value
      matcher = "CONTAINS_STRING"
    }
  }

  monitored_resource {
    type = "uptime_url"
    labels = {
      project_id = var.gcp_project_id
      host       = var.staging_frontend_host
    }
  }

  depends_on = [
    module.enable_google_apis
  ]
}

# Alert Policy 1: Staging endpoint availability (uptime check failure)
resource "google_monitoring_alert_policy" "staging_endpoint_down" {
  count = length(local.staging_endpoints) > 0 ? 1 : 0

  project      = var.gcp_project_id
  display_name = "[Staging] Frontend Endpoint Unreachable"
  combiner     = "OR"
  enabled      = true

  notification_channels = local.staging_notification_channels

  documentation {
    mime_type = "text/markdown"
    content   = "One or more staging endpoints (`/`, `/_healthz`, `/cart`) on `${var.staging_frontend_host}` failed uptime checks from multiple regions for over 2 minutes. Check pods in the `staging` namespace on cluster `${var.name}`."
  }

  dynamic "conditions" {
    for_each = google_monitoring_uptime_check_config.staging_endpoints
    content {
      display_name = "${conditions.value.display_name} uptime check failed"

      condition_threshold {
        filter          = "metric.type=\"monitoring.googleapis.com/uptime_check/check_passed\" AND resource.type=\"uptime_url\" AND metric.label.check_id=\"${conditions.value.uptime_check_id}\""
        duration        = "120s"
        comparison      = "COMPARISON_GT"
        threshold_value = 1

        aggregations {
          alignment_period     = "60s"
          per_series_aligner   = "ALIGN_NEXT_OLDER"
          cross_series_reducer = "REDUCE_COUNT_FALSE"
          group_by_fields      = ["resource.label.host"]
        }

        trigger {
          count = 1
        }
      }
    }
  }

  depends_on = [
    module.enable_google_apis
  ]
}

# Alert Policy 2: Staging endpoint high latency (> 2000ms)
resource "google_monitoring_alert_policy" "staging_endpoint_latency" {
  count = length(local.staging_endpoints) > 0 ? 1 : 0

  project      = var.gcp_project_id
  display_name = "[Staging] Frontend Endpoint High Latency (> 2s)"
  combiner     = "OR"
  enabled      = true

  notification_channels = local.staging_notification_channels

  documentation {
    mime_type = "text/markdown"
    content   = "Uptime check latency for a staging endpoint on `${var.staging_frontend_host}` exceeded 2000ms for 5 minutes."
  }

  dynamic "conditions" {
    for_each = google_monitoring_uptime_check_config.staging_endpoints
    content {
      display_name = "${conditions.value.display_name} latency > 2000ms"

      condition_threshold {
        filter          = "metric.type=\"monitoring.googleapis.com/uptime_check/request_latency\" AND resource.type=\"uptime_url\" AND metric.label.check_id=\"${conditions.value.uptime_check_id}\""
        duration        = "300s"
        comparison      = "COMPARISON_GT"
        threshold_value = 2000

        aggregations {
          alignment_period     = "60s"
          per_series_aligner   = "ALIGN_MEAN"
          cross_series_reducer = "REDUCE_PERCENTILE_95"
          group_by_fields      = ["resource.label.host"]
        }

        trigger {
          count = 1
        }
      }
    }
  }

  depends_on = [
    module.enable_google_apis
  ]
}

# Alert Policy 3: Staging container crash / restart loop
resource "google_monitoring_alert_policy" "staging_pod_restarts" {
  count = var.enable_staging ? 1 : 0

  project      = var.gcp_project_id
  display_name = "[Staging] Container Restart Spike"
  combiner     = "OR"
  enabled      = true

  notification_channels = local.staging_notification_channels

  documentation {
    mime_type = "text/markdown"
    content   = "A container in the `staging` namespace on GKE cluster `${var.name}` restarted more than 3 times in 5 minutes."
  }

  conditions {
    display_name = "Staging container restarts > 3 in 5m"

    condition_threshold {
      filter          = "metric.type=\"kubernetes.io/container/restart_count\" AND resource.type=\"k8s_container\" AND resource.labels.cluster_name=\"${var.name}\" AND resource.labels.namespace_name=\"staging\""
      duration        = "0s"
      comparison      = "COMPARISON_GT"
      threshold_value = 3

      aggregations {
        alignment_period   = "300s"
        per_series_aligner = "ALIGN_DELTA"
      }

      trigger {
        count = 1
      }
    }
  }

  depends_on = [
    module.enable_google_apis
  ]
}
