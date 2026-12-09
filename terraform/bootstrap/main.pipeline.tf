# Created in bootstrap, which CI never applies, so no pipeline apply can
# change the identity it runs as. Its binding trusts only the main-only
# `apply` environment.
resource "google_service_account" "pipeline" {
  provider = google.platform

  project      = local.platform_project
  account_id   = "gcp-landingzone-apply"
  display_name = "gcp-landingzone apply"
  description  = "cd-terraform for gcp-landingzone's pipeline-applied components (GitHub environment `apply`, main only)"

  depends_on = [google_project_service.this]
}

resource "google_service_account_iam_member" "pipeline_federation" {
  provider = google.platform

  service_account_id = google_service_account.pipeline.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "principal://iam.googleapis.com/${google_iam_workload_identity_pool.github.name}/subject/${var.pipeline_identity.subject}"
}

resource "google_folder_iam_member" "pipeline" {
  provider = google.platform
  for_each = local.pipeline_folder_roles

  folder = google_folder.apps.name
  role   = each.key
  member = google_service_account.pipeline.member
}

resource "google_project_iam_member" "pipeline_platform" {
  provider = google.platform
  for_each = local.pipeline_platform_roles

  project = local.platform_project
  role    = each.key
  member  = google_service_account.pipeline.member
}

# Listing is checked against the bucket, so a prefix condition can't cover it.
resource "google_storage_bucket_iam_member" "pipeline_state" {
  provider = google.platform

  bucket = google_storage_bucket.tfstate.name
  role   = "roles/storage.objectAdmin"
  member = google_service_account.pipeline.member

  condition {
    title       = "gcp-landingzone state only"
    description = "Objects under gcp-landingzone/"
    expression  = "resource.name.startsWith(\"projects/_/buckets/${google_storage_bucket.tfstate.name}/objects/gcp-landingzone/\")"
  }
}

resource "google_storage_bucket_iam_member" "pipeline_state_list" {
  provider = google.platform

  bucket = google_storage_bucket.tfstate.name
  role   = "roles/storage.legacyBucketReader"
  member = google_service_account.pipeline.member
}
