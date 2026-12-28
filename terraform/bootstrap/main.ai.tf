# The estate's shared AI: apps on any cloud call Gemini in the ai project, through
# appkit.ai or their own client. The project holds no data, because a request can
# name a file in its own project's buckets, which Google may read as itself.
# One permission, not roles/aiplatform.user, which can also create resources.
resource "google_project_iam_custom_role" "ai_caller" {
  provider = google.platform

  project     = local.ai_project
  role_id     = "aiCaller"
  title       = "AI caller"
  description = "Call a model on Vertex AI, and nothing else there"
  permissions = ["aiplatform.endpoints.predict"]

  depends_on = [google_project_service.this]
}

resource "google_project_iam_member" "ai_caller" {
  provider = google.platform
  for_each = local.ai_caller_members

  project = local.ai_project
  role    = google_project_iam_custom_role.ai_caller.name
  member  = each.value
}

# Its own pool, so an AWS identity can never match a binding written for GitHub.
resource "google_iam_workload_identity_pool" "aws" {
  provider = google.platform

  project                   = local.platform_project
  workload_identity_pool_id = "aws-account"
  display_name              = "AWS"
  description               = "The estate's AWS account's roles"

  depends_on = [google_project_service.this]
}

resource "google_iam_workload_identity_pool_provider" "aws" {
  # checkov:skip=CKV_GCP_125: checks a GitHub Actions trust; this one is AWS.
  provider = google.platform

  project                            = local.platform_project
  workload_identity_pool_id          = google_iam_workload_identity_pool.aws.workload_identity_pool_id
  workload_identity_pool_provider_id = "aws-account"
  display_name                       = "AWS account"

  attribute_mapping = {
    "google.subject"     = "assertion.arn"
    "attribute.aws_role" = "assertion.arn.extract('assumed-role/{role}/')"
  }

  # Assumed roles only: an IAM user has no role to match a binding on.
  attribute_condition = "assertion.arn.startsWith('arn:aws:sts::${var.aws_account_id}:assumed-role/')"

  aws {
    account_id = var.aws_account_id
  }
}
