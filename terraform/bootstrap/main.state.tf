# One bucket: a GCS grant can be conditioned on an object prefix, which keeps
# one app out of another's state.
resource "google_storage_bucket" "tfstate" {
  provider = google.platform

  # checkov:skip=CKV_GCP_62: access logs would only record every plan's reads.
  name     = var.state_bucket_name
  project  = local.platform_project
  location = upper(var.region)

  storage_class               = "STANDARD"
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"

  versioning {
    enabled = true
  }

  soft_delete_policy {
    retention_duration_seconds = 30 * 24 * 60 * 60
  }

  lifecycle_rule {
    condition {
      num_newer_versions = 20
      with_state         = "ARCHIVED"
    }
    action {
      type = "Delete"
    }
  }

  labels = local.labels

  lifecycle {
    prevent_destroy = true
  }

  depends_on = [google_project_service.this]
}

# Applied by a person, so nothing CI applies can widen access to state.
resource "google_storage_bucket_iam_member" "consumer_state" {
  provider = google.platform
  for_each = var.apps

  bucket = google_storage_bucket.tfstate.name
  role   = "roles/storage.objectAdmin"
  member = google_service_account.app_deploy[each.key].member

  condition {
    title       = "${each.key} state only"
    description = "Objects under ${each.key}/"
    expression  = "resource.name.startsWith(\"projects/_/buckets/${google_storage_bucket.tfstate.name}/objects/${each.key}/\")"
  }
}

# Listing is checked against the bucket, so the prefix condition above can't
# allow it, and the gcs backend lists objects to find workspaces.
resource "google_storage_bucket_iam_member" "consumer_state_list" {
  provider = google.platform
  for_each = var.apps

  bucket = google_storage_bucket.tfstate.name
  role   = "roles/storage.legacyBucketReader"
  member = google_service_account.app_deploy[each.key].member
}
