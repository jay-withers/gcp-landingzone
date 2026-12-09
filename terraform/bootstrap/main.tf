resource "google_folder" "apps" {
  display_name = "apps"
  parent       = "organizations/${var.org_id}"

  deletion_protection = true
}

# Made with gcloud before the first apply and adopted here: until it exists
# there is no quota project, so nothing on the platform alias can be planned.
import {
  to = google_project.this["platform"]
  id = var.projects["platform"].project_id
}

resource "google_project" "this" {
  # checkov:skip=CKV2_GCP_5: Data Access logs would bill for every read and
  #   say nothing anyone acts on.
  for_each = var.projects

  project_id      = each.value.project_id
  name            = each.value.name
  org_id          = each.value.in_apps_folder ? null : var.org_id
  folder_id       = each.value.in_apps_folder ? google_folder.apps.folder_id : null
  billing_account = var.billing_account

  # Stated as well as enforced by compute.skipDefaultNetworkCreation: a project
  # created in the same first apply may beat the policies.
  auto_create_network = false

  # A deleted project's ID is never recoverable, and health's holds its data.
  deletion_policy = "PREVENT"

  labels = local.labels
}

resource "google_project_service" "this" {
  for_each = local.project_services

  project = google_project.this[each.value.project].project_id
  service = each.value.service

  # Turning an API off can delete what uses it.
  disable_on_destroy = false
}
