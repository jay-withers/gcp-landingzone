# A deleted pool or provider holds its ID for 30 days, so renaming either is a
# month's wait, not an apply.
resource "google_iam_workload_identity_pool" "github" {
  provider = google.platform

  project                   = local.platform_project
  workload_identity_pool_id = "github"
  display_name              = "GitHub Actions"
  description               = "jay-withers repositories' GitHub Actions workflows"

  depends_on = [google_project_service.this]
}

resource "google_iam_workload_identity_pool_provider" "github" {
  # checkov:skip=CKV_GCP_125: one pool for several repos; each service
  #   account's binding names one full subject instead, as Google recommends.
  provider = google.platform

  project                            = local.platform_project
  workload_identity_pool_id          = google_iam_workload_identity_pool.github.workload_identity_pool_id
  workload_identity_pool_provider_id = "github-actions"
  display_name                       = "GitHub Actions OIDC"

  # The immutable subject form (owner and repo IDs), so a recreated repo never
  # inherits another's access.
  attribute_mapping = {
    "google.subject"                = "assertion.sub"
    "attribute.repository_id"       = "assertion.repository_id"
    "attribute.repository_owner_id" = "assertion.repository_owner_id"
    "attribute.environment"         = "assertion.environment"
  }

  # By owner ID, which survives a rename, not by login.
  attribute_condition = "assertion.repository_owner_id == \"${var.github_owner_id}\""

  oidc {
    issuer_uri = "https://token.actions.githubusercontent.com"
  }
}
