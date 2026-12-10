resource "google_artifact_registry_repository" "ghcr" {
  # checkov:skip=CKV_GCP_84: it caches public images; a customer key would
  #   cost a Cloud KMS key a month and protect nothing secret.
  project       = var.platform_project
  repository_id = "ghcr"
  location      = var.region
  format        = "DOCKER"
  mode          = "REMOTE_REPOSITORY"
  description   = "Pull-through cache of ghcr.io, so Cloud Run can run the estate's images"

  remote_repository_config {
    description = "ghcr.io"

    docker_repository {
      custom_repository {
        uri = "https://ghcr.io"
      }
    }
  }

  cleanup_policy_dry_run = false

  cleanup_policies {
    id     = "expire-cache"
    action = "DELETE"

    condition {
      older_than = "${var.cleanup_after_days * 86400}s"
    }
  }

  labels = local.labels
}

# The service agent, not the runtime service account, pulls the image.
resource "google_artifact_registry_repository_iam_member" "reader" {
  for_each = var.readers

  project    = google_artifact_registry_repository.ghcr.project
  location   = google_artifact_registry_repository.ghcr.location
  repository = google_artifact_registry_repository.ghcr.name
  role       = "roles/artifactregistry.reader"
  member     = "serviceAccount:service-${data.google_project.reader[each.key].number}@serverless-robot-prod.iam.gserviceaccount.com"
}

# Creating or updating a service or job also needs read access to its image.
resource "google_artifact_registry_repository_iam_member" "deployer" {
  for_each = var.readers

  project    = google_artifact_registry_repository.ghcr.project
  location   = google_artifact_registry_repository.ghcr.location
  repository = google_artifact_registry_repository.ghcr.name
  role       = "roles/artifactregistry.reader"
  member     = "serviceAccount:${each.key}-deploy@${each.value}.iam.gserviceaccount.com"
}
