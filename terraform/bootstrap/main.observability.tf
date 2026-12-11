# The estate's central log store, read by the gcp-observability app. Here
# because the sinks sit on the apps folder and the platform project, which no
# app's deploy identity reaches.
resource "google_logging_project_bucket_config" "estate" {
  provider = google.platform

  project          = google_project.this[var.observability_project].project_id
  location         = var.region
  bucket_id        = "estate"
  description      = "Every project's logs and the pipelines' events"
  retention_days   = 30
  enable_analytics = true

  depends_on = [google_project_service.this]
}

resource "google_logging_folder_sink" "estate" {
  provider = google.platform

  name             = "estate"
  folder           = google_folder.apps.name
  include_children = true
  destination      = "logging.googleapis.com/${google_logging_project_bucket_config.estate.id}"
}

resource "google_logging_project_sink" "estate" {
  provider = google.platform

  name                   = "estate"
  project                = local.platform_project
  destination            = "logging.googleapis.com/${google_logging_project_bucket_config.estate.id}"
  unique_writer_identity = true
}

resource "google_project_iam_member" "estate_sink" {
  provider = google.platform
  for_each = {
    folder   = google_logging_folder_sink.estate.writer_identity
    platform = google_logging_project_sink.estate.writer_identity
  }

  project = google_project.this[var.observability_project].project_id
  role    = "roles/logging.bucketWriter"
  member  = each.value
}

# Every app's pipeline records its deploys in the observability project.
resource "google_project_iam_member" "event_writer" {
  provider = google.platform
  for_each = var.apps

  project = google_project.this[var.observability_project].project_id
  role    = "roles/logging.logWriter"
  member  = google_service_account.app_deploy[each.key].member
}

resource "google_monitoring_monitored_project" "this" {
  provider = google.platform
  for_each = setsubtract(keys(var.projects), [var.observability_project])

  metrics_scope = "locations/global/metricsScopes/${google_project.this[var.observability_project].project_id}"
  name          = google_project.this[each.key].project_id

  depends_on = [google_project_service.this]
}

# The billing account's export into this dataset is switched on in the
# console; no API does it.
resource "google_bigquery_dataset" "billing_export" {
  # checkov:skip=CKV_GCP_81: a customer key would cost a Cloud KMS key a month
  #   to protect the estate's own pennies of spend.
  provider = google.platform

  project     = google_project.this[var.observability_project].project_id
  dataset_id  = "billing_export"
  description = "Cloud Billing's standard usage cost export"
  location    = var.region

  labels = local.labels

  depends_on = [google_project_service.this]
}

# The app's pipeline summarises costs from it (gcp-observability's workflow).
resource "google_bigquery_dataset_iam_member" "billing_reader" {
  provider = google.platform

  project    = google_bigquery_dataset.billing_export.project
  dataset_id = google_bigquery_dataset.billing_export.dataset_id
  role       = "roles/bigquery.dataViewer"
  member     = google_service_account.app_deploy[var.observability_app].member
}

resource "google_project_iam_member" "billing_query" {
  provider = google.platform

  project = google_project.this[var.observability_project].project_id
  role    = "roles/bigquery.jobUser"
  member  = google_service_account.app_deploy[var.observability_app].member
}

# What the dashboard itself reads. Its account is created by gcp-observability's
# Terraform, so apply that first.
resource "google_logging_log_view_iam_member" "app" {
  provider = google.platform

  parent   = "projects/${google_logging_project_bucket_config.estate.project}"
  location = var.region
  bucket   = google_logging_project_bucket_config.estate.bucket_id
  name     = "_AllLogs"
  role     = "roles/logging.viewAccessor"
  member   = local.observability_reader
}

resource "google_project_iam_member" "app_metrics" {
  provider = google.platform

  project = google_project.this[var.observability_project].project_id
  role    = "roles/monitoring.viewer"
  member  = local.observability_reader
}

resource "google_folder_iam_member" "app_run" {
  provider = google.platform

  folder = google_folder.apps.name
  role   = "roles/run.viewer"
  member = local.observability_reader
}
