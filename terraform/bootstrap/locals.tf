locals {
  labels = merge({
    managed-by = "terraform"
    repo       = "gcp-landingzone"
  }, var.labels)

  platform_project = google_project.this["platform"].project_id

  ai_project = google_project.this["ai"].project_id

  observability_reader = "serviceAccount:observability-app@${var.projects[var.observability_project].project_id}.iam.gserviceaccount.com"

  health_runtime = "serviceAccount:health@${var.projects["health"].project_id}.iam.gserviceaccount.com"

  ai_caller_members = {
    for key, c in var.ai_callers : key => (
      c.service_account != null
      ? "serviceAccount:${c.service_account}"
      : "principalSet://iam.googleapis.com/${google_iam_workload_identity_pool.aws.name}/attribute.aws_role/${c.aws_role}"
    )
  }

  project_services = merge([
    for key, p in var.projects : {
      for s in p.services : "${key}/${s}" => {
        project = key
        service = s
      }
    }
  ]...)

  org_policies = merge(
    {
      for c in [
        # The managed constraint Google enforces on new organizations, in place
        # of iam.disableServiceAccountKeyCreation.
        "iam.managed.disableServiceAccountKeyCreation",
        "iam.disableServiceAccountKeyUpload",
        # Otherwise new projects' default service accounts get Editor.
        "iam.automaticIamGrantsForDefaultServiceAccounts",
        "storage.uniformBucketLevelAccess",
        "storage.publicAccessPrevention",
        "compute.skipDefaultNetworkCreation",
      ] : c => { enforce = true, allowed_values = [] }
    },
    {
      "gcp.resourceLocations" = {
        enforce        = false
        allowed_values = var.allowed_locations
      }
      # Also rules out allUsers; public_invoker_projects lifts it per project.
      "iam.allowedPolicyMemberDomains" = {
        enforce        = false
        allowed_values = [data.google_organization.this.directory_customer_id]
      }
    },
  )

  # Nothing that can create, bind or grant to an identity, so nothing CI
  # applies can reach an app's identity or its state.
  pipeline_folder_roles = toset([
    "roles/browser",
    "roles/serviceusage.serviceUsageConsumer",
  ])

  # No project-level IAM, and no setIamPolicy on its runtime accounts, so it
  # can't re-bind any account's trust, its own included.
  app_deploy_roles = [
    "roles/browser",
    "roles/cloudscheduler.admin",
    "roles/iam.serviceAccountUser",
    "roles/logging.configWriter",
    "roles/monitoring.editor",
    "roles/run.admin",
    "roles/secretmanager.admin",
    "roles/serviceusage.serviceUsageConsumer",
    "roles/storage.admin",
  ]

  app_deploy_grants = merge([
    for key, a in var.apps : {
      for role in local.app_deploy_roles : "${key}/${role}" => {
        app  = key
        role = role
      }
      # Its project holds the estate's log bucket, which its pipeline must
      # not be able to delete or filter.
      if !(key == var.observability_app && role == "roles/logging.configWriter")
    }
  ]...)

  app_projects = toset([for a in values(var.apps) : a.project])

  pipeline_platform_roles = toset([
    "roles/artifactregistry.admin",
    "roles/browser",
    "roles/serviceusage.serviceUsageConsumer",
  ])
}
