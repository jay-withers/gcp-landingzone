# A service account rather than the GitHub principal, because only an email can
# be made a verified domain owner in Search Console, which a Cloud Run domain
# mapping needs. Add `<key>-deploy@<project>.iam.gserviceaccount.com` there
# before the app's first apply with a custom domain.
resource "google_service_account" "app_deploy" {
  provider = google.platform
  for_each = var.apps

  project      = google_project.this[each.value.project].project_id
  account_id   = "${each.key}-deploy"
  display_name = "${each.key} deploy"
  description  = "${each.key}'s pipeline: Terraform and make deploy (GitHub ${each.value.subject})"

  depends_on = [google_project_service.this]
}

resource "google_service_account_iam_member" "app_deploy_federation" {
  provider = google.platform
  for_each = var.apps

  service_account_id = google_service_account.app_deploy[each.key].name
  role               = "roles/iam.workloadIdentityUser"
  member             = "principal://iam.googleapis.com/${google_iam_workload_identity_pool.github.name}/subject/${each.value.subject}"
}

# Not roles/iam.serviceAccountAdmin: its setIamPolicy would let the deploy
# identity bind any GitHub subject to itself.
resource "google_project_iam_custom_role" "app_service_accounts" {
  provider = google.platform
  for_each = local.app_projects

  project     = google_project.this[each.key].project_id
  role_id     = "appServiceAccountManager"
  title       = "App service account manager"
  description = "Create, update and delete the app's service accounts; never their IAM policy"
  permissions = [
    "iam.serviceAccounts.create",
    "iam.serviceAccounts.delete",
    "iam.serviceAccounts.disable",
    "iam.serviceAccounts.enable",
    "iam.serviceAccounts.get",
    "iam.serviceAccounts.getIamPolicy",
    "iam.serviceAccounts.list",
    "iam.serviceAccounts.undelete",
    "iam.serviceAccounts.update",
  ]

  depends_on = [google_project_service.this]
}

resource "google_project_iam_member" "app_deploy_service_accounts" {
  provider = google.platform
  for_each = var.apps

  project = google_project.this[each.value.project].project_id
  role    = google_project_iam_custom_role.app_service_accounts[each.value.project].name
  member  = google_service_account.app_deploy[each.key].member
}

resource "google_project_iam_member" "app_deploy" {
  provider = google.platform
  for_each = local.app_deploy_grants

  project = google_project.this[var.apps[each.value.app].project].project_id
  role    = each.value.role
  member  = google_service_account.app_deploy[each.value.app].member
}

# health's insights and chat call Gemini. One permission, not
# roles/aiplatform.user, which can also create and delete Vertex AI resources.
resource "google_project_iam_custom_role" "model_caller" {
  provider = google.platform

  project     = google_project.this["health"].project_id
  role_id     = "modelCaller"
  title       = "Model caller"
  description = "Call a model on Vertex AI, and nothing else there"
  permissions = ["aiplatform.endpoints.predict"]

  depends_on = [google_project_service.this]
}

# The account is created by health's Terraform, so apply that first.
resource "google_project_iam_member" "health_model_caller" {
  provider = google.platform

  project = google_project.this["health"].project_id
  role    = google_project_iam_custom_role.model_caller.name
  member  = local.health_runtime
}

# A deny policy wins over every allow, so no one can delete a bucket in an app
# project, not even an owner. Applying it needs roles/iam.denyAdmin.
resource "google_iam_deny_policy" "no_bucket_delete" {
  provider = google.platform
  for_each = local.app_projects

  parent       = urlencode("cloudresourcemanager.googleapis.com/projects/${google_project.this[each.key].project_id}")
  name         = "no-bucket-delete"
  display_name = "No bucket deletion: stores of record"

  rules {
    description = "Buckets in an app project hold its data; remove this policy (gcp-landingzone bootstrap) to delete one."
    deny_rule {
      denied_principals  = ["principalSet://goog/public:all"]
      denied_permissions = ["storage.googleapis.com/buckets.delete"]
    }
  }

  depends_on = [google_project_service.this]
}
