terraform {
  # 1.9: a variable validation refers to a local.
  required_version = ">= 1.9"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.0"
    }
  }

  # `bootstrap/`, outside the pipeline identity's prefix grant. A fresh
  # organization has no bucket yet: see the README's "Manual steps".
  backend "gcs" {
    # A backend can't read variables.
    bucket = "jaywithers-tfstate"
    prefix = "bootstrap"
  }
}

# Personal credentials bill these calls to the ADC quota project.
provider "google" {}

# Org Policy, Billing Budgets and IAM refuse a personal call that names no
# quota project.
provider "google" {
  alias                 = "platform"
  billing_project       = var.projects["platform"].project_id
  user_project_override = true
}
