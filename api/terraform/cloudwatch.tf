# Download limits fail open: when the charge to download-service cannot be
# made, links are still signed and the api logs a line starting with
# download_budget_check_failed. Count those lines and alarm on any.
# The api's container logs go to the ECS cluster's log group (stream prefix
# "api"); the marker only appears in the api's lines.

resource "aws_cloudwatch_log_metric_filter" "download_budget_check_failures" {
  name           = "${var.environment_name}-${var.service_name}-download-budget-check-failures"
  log_group_name = data.terraform_remote_state.ecs_cluster.outputs.cloudwatch_log_group_name
  pattern        = "\"download_budget_check_failed\""

  metric_transformation {
    name          = "DownloadBudgetCheckFailures"
    namespace     = "Pennsieve/API"
    value         = "1"
    default_value = "0"
  }
}

# No actions: prod routes all alarms to Slack.
resource "aws_cloudwatch_metric_alarm" "download_budget_check_failures" {
  alarm_name          = "${var.environment_name}-${var.service_name}-download-budget-check-failures"
  alarm_description   = "Download limit checks against download-service failed; downloads were let through without being charged."
  namespace           = "Pennsieve/API"
  metric_name         = "DownloadBudgetCheckFailures"
  statistic           = "Sum"
  period              = 300
  evaluation_periods  = 1
  threshold           = 0
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
}
