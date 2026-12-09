locals {
  labels = merge({
    managed-by = "terraform"
    repo       = "gcp-landingzone"
  }, var.labels)
}
