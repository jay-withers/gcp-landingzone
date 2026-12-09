# For the project number in each reader's Cloud Run service agent email.
data "google_project" "reader" {
  for_each = var.readers

  project_id = each.value
}
