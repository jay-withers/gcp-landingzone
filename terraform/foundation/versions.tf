terraform {
  required_version = ">= 1.9"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.0"
    }
  }

  # Under gcp-landingzone/, the only prefix the pipeline identity can write.
  backend "gcs" {
    bucket = "jaywithers-tfstate"
    prefix = "gcp-landingzone/foundation"
  }
}

provider "google" {
  project = var.platform_project
  region  = var.region
}
