mock_provider "google" {
  # IAM members are validated even against a mock.
  mock_data "google_project" {
    defaults = {
      number = "123456789012"
    }
  }
}

run "proxy" {
  command = plan

  assert {
    condition     = google_artifact_registry_repository.ghcr.repository_id == "ghcr" && google_artifact_registry_repository.ghcr.project == "jaywithers-platform" && google_artifact_registry_repository.ghcr.location == "europe-west1"
    error_message = "The proxy is `ghcr` in the platform project, in europe-west1."
  }

  assert {
    condition     = google_artifact_registry_repository.ghcr.format == "DOCKER" && google_artifact_registry_repository.ghcr.mode == "REMOTE_REPOSITORY"
    error_message = "The proxy is a Docker remote repository."
  }

  assert {
    condition     = google_artifact_registry_repository.ghcr.remote_repository_config[0].docker_repository[0].custom_repository[0].uri == "https://ghcr.io"
    error_message = "The proxy's upstream is ghcr.io."
  }

  assert {
    condition     = length(google_artifact_registry_repository.ghcr.remote_repository_config[0].upstream_credentials) == 0
    error_message = "ghcr.io's images are public: the proxy holds no upstream credentials."
  }

  assert {
    condition = anytrue([
      for p in google_artifact_registry_repository.ghcr.cleanup_policies :
      p.action == "DELETE" && p.condition[0].older_than == "2592000s"
    ])
    error_message = "Cached images are deleted after 30 days."
  }

  assert {
    condition     = google_artifact_registry_repository.ghcr.cleanup_policy_dry_run == false
    error_message = "The cleanup policy deletes, not just reports."
  }

  assert {
    condition     = output.repository == "europe-west1-docker.pkg.dev/jaywithers-platform/ghcr"
    error_message = "The output is the path images are pulled through."
  }
}

run "readers" {
  command = plan

  assert {
    condition     = keys(google_artifact_registry_repository_iam_member.reader) == ["finances", "health", "observability"]
    error_message = "Only the three apps read through the proxy."
  }

  assert {
    condition     = google_artifact_registry_repository_iam_member.reader["health"].member == "serviceAccount:service-123456789012@serverless-robot-prod.iam.gserviceaccount.com"
    error_message = "health's Cloud Run service agent is the reader."
  }

  assert {
    condition     = google_artifact_registry_repository_iam_member.reader["health"].role == "roles/artifactregistry.reader"
    error_message = "Readers can pull and nothing more."
  }

  assert {
    condition     = data.google_project.reader["health"].project_id == "jaywithers-health-dev"
    error_message = "health's service agent is looked up in its own project."
  }
}

run "deployers" {
  command = plan

  assert {
    condition     = google_artifact_registry_repository_iam_member.deployer["health"].member == "serviceAccount:health-deploy@jaywithers-health-dev.iam.gserviceaccount.com"
    error_message = "health's deploy identity reads the images it deploys."
  }

  assert {
    condition     = google_artifact_registry_repository_iam_member.deployer["health"].role == "roles/artifactregistry.reader"
    error_message = "Deployers can pull and nothing more."
  }
}

run "cleanup_days_must_be_positive" {
  command = plan

  variables {
    cleanup_after_days = 0
  }

  expect_failures = [var.cleanup_after_days]
}

run "cleanup_days_must_be_whole_not_fractional" {
  command = plan

  variables {
    cleanup_after_days = 1.5
  }

  expect_failures = [var.cleanup_after_days]
}
