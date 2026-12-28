org_id          = "668995077740"
billing_account = "01B172-6360A2-5D15E2"

region            = "europe-west1"
allowed_locations = ["in:europe-west1-locations"]

projects = {
  platform = {
    project_id     = "jaywithers-platform"
    name           = "platform"
    in_apps_folder = false
    services = [
      "artifactregistry.googleapis.com",
      "bigquery.googleapis.com",
      "billingbudgets.googleapis.com",
      "cloudbilling.googleapis.com",
      "cloudresourcemanager.googleapis.com",
      "iam.googleapis.com",
      "iamcredentials.googleapis.com",
      "logging.googleapis.com",
      "monitoring.googleapis.com",
      "orgpolicy.googleapis.com",
      "serviceusage.googleapis.com",
      "storage.googleapis.com",
      "sts.googleapis.com",
    ]
  }

  health = {
    project_id = "jaywithers-health-dev"
    name       = "health-dev"
    services = [
      "aiplatform.googleapis.com",
      "cloudresourcemanager.googleapis.com",
      "cloudscheduler.googleapis.com",
      "iam.googleapis.com",
      "iamcredentials.googleapis.com",
      "logging.googleapis.com",
      "monitoring.googleapis.com",
      "run.googleapis.com",
      "secretmanager.googleapis.com",
      "serviceusage.googleapis.com",
      "storage.googleapis.com",
    ]
  }

  finances = {
    project_id = "jaywithers-finances-dev"
    name       = "finances-dev"
    services = [
      "cloudresourcemanager.googleapis.com",
      "cloudscheduler.googleapis.com",
      "iam.googleapis.com",
      "iamcredentials.googleapis.com",
      "logging.googleapis.com",
      "monitoring.googleapis.com",
      "run.googleapis.com",
      "secretmanager.googleapis.com",
      "serviceusage.googleapis.com",
      "storage.googleapis.com",
    ]
  }

  observability = {
    project_id = "jaywithers-observability-dev"
    name       = "observability-dev"
    services = [
      "bigquery.googleapis.com",
      "cloudresourcemanager.googleapis.com",
      "iam.googleapis.com",
      "iamcredentials.googleapis.com",
      "logging.googleapis.com",
      "monitoring.googleapis.com",
      "run.googleapis.com",
      "secretmanager.googleapis.com",
      "serviceusage.googleapis.com",
      "storage.googleapis.com",
    ]
  }

  # Never storage.googleapis.com, or anything else that holds data: see main.ai.tf.
  ai = {
    project_id = "jaywithers-ai"
    name       = "shared-ai"
    services = [
      "aiplatform.googleapis.com",
      "cloudresourcemanager.googleapis.com",
      "iam.googleapis.com",
      "logging.googleapis.com",
      "monitoring.googleapis.com",
      "serviceusage.googleapis.com",
    ]
  }
}

public_invoker_projects = ["finances", "health", "observability"]

# Only needed again for a new organization. Google also set
# essentialcontacts.managed.allowedContactDomains and
# compute.managed.restrictProtocolForwardingCreationForTypes, deliberately
# left alone.
org_policies_to_adopt = []

github_owner_id = "288264678"

pipeline_identity = {
  subject = "repo:jay-withers@288264678/gcp-landingzone@1467951828:environment:apply"
}

state_bucket_name = "jaywithers-tfstate"

apps = {
  health = {
    project = "health"
    subject = "repo:jay-withers@288264678/health@1377247331:environment:dev"
  }

  finances = {
    project = "finances"
    subject = "repo:jay-withers@288264678/finances@1378468658:environment:dev"
  }

  observability = {
    project = "observability"
    subject = "repo:jay-withers@288264678/gcp-observability@1492505738:environment:dev"
  }
}

budget_amount = 5

aws_account_id = "346899848944"

ai_callers = {
  health = {
    service_account = "health@jaywithers-health-dev.iam.gserviceaccount.com"
  }

  repo-agent = {
    aws_role = "repoagent-dev-function"
  }
}
