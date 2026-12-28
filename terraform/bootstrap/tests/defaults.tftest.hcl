mock_provider "google" {}

mock_provider "google" {
  alias = "platform"

  # IAM members are validated even against a mock.
  mock_resource "google_service_account" {
    defaults = {
      email  = "gcp-landingzone-apply@jaywithers-platform.iam.gserviceaccount.com"
      member = "serviceAccount:gcp-landingzone-apply@jaywithers-platform.iam.gserviceaccount.com"
      name   = "projects/jaywithers-platform/serviceAccounts/gcp-landingzone-apply@jaywithers-platform.iam.gserviceaccount.com"
    }
  }

  mock_resource "google_iam_workload_identity_pool" {
    defaults = {
      name = "projects/123456789/locations/global/workloadIdentityPools/github"
    }
  }

  mock_resource "google_project_iam_custom_role" {
    defaults = {
      name = "projects/jaywithers-platform/roles/tfstateIamAdmin"
    }
  }
}

override_resource {
  target = google_service_account.app_deploy["finances"]
  values = {
    email  = "finances-deploy@jaywithers-finances-dev.iam.gserviceaccount.com"
    member = "serviceAccount:finances-deploy@jaywithers-finances-dev.iam.gserviceaccount.com"
    name   = "projects/jaywithers-finances-dev/serviceAccounts/finances-deploy@jaywithers-finances-dev.iam.gserviceaccount.com"
  }
}

override_resource {
  target = google_service_account.app_deploy["health"]
  values = {
    email  = "health-deploy@jaywithers-health-dev.iam.gserviceaccount.com"
    member = "serviceAccount:health-deploy@jaywithers-health-dev.iam.gserviceaccount.com"
    name   = "projects/jaywithers-health-dev/serviceAccounts/health-deploy@jaywithers-health-dev.iam.gserviceaccount.com"
  }
}

override_resource {
  target = google_service_account.app_deploy["observability"]
  values = {
    email  = "observability-deploy@jaywithers-observability-dev.iam.gserviceaccount.com"
    member = "serviceAccount:observability-deploy@jaywithers-observability-dev.iam.gserviceaccount.com"
    name   = "projects/jaywithers-observability-dev/serviceAccounts/observability-deploy@jaywithers-observability-dev.iam.gserviceaccount.com"
  }
}

override_resource {
  target = google_project_iam_custom_role.model_caller
  values = {
    name = "projects/jaywithers-health-dev/roles/modelCaller"
  }
}

override_resource {
  target = google_project_iam_custom_role.ai_caller
  values = {
    name = "projects/jaywithers-ai/roles/aiCaller"
  }
}

override_resource {
  target = google_iam_workload_identity_pool.aws
  values = {
    name = "projects/123456789/locations/global/workloadIdentityPools/aws-account"
  }
}

override_resource {
  target = google_logging_folder_sink.estate
  values = {
    writer_identity = "serviceAccount:service-folder-1@gcp-sa-logging.iam.gserviceaccount.com"
  }
}

override_resource {
  target = google_logging_project_sink.estate
  values = {
    writer_identity = "serviceAccount:service-2@gcp-sa-logging.iam.gserviceaccount.com"
  }
}

override_resource {
  target = google_project.this["platform"]
  values = {
    number = "123456789"
  }
}

variables {
  # A mocked provider can't import.
  org_policies_to_adopt = []
}

run "guardrails" {
  command = plan

  assert {
    condition     = google_org_policy_policy.org["gcp.resourceLocations"].spec[0].rules[0].values[0].allowed_values == tolist(["in:europe-west1-locations"])
    error_message = "Resources must be confined to europe-west1."
  }

  assert {
    condition     = google_org_policy_policy.org["iam.managed.disableServiceAccountKeyCreation"].spec[0].rules[0].enforce == "TRUE"
    error_message = "Service account keys must be forbidden, through the managed constraint."
  }

  assert {
    condition     = keys(google_org_policy_policy.public_invoker) == ["finances", "health", "observability"]
    error_message = "Only the two public apps may grant allUsers."
  }

  assert {
    condition     = google_org_policy_policy.public_invoker["health"].spec[0].inherit_from_parent == false
    error_message = "health's exemption must not inherit the domain restriction."
  }
}

run "projects" {
  command = plan

  assert {
    condition     = google_project.this["platform"].org_id == "668995077740" && google_project.this["platform"].folder_id == null
    error_message = "The platform project sits at the organization root."
  }

  assert {
    condition     = google_project.this["health"].org_id == null
    error_message = "App projects sit in the apps folder."
  }

  assert {
    condition     = alltrue([for p in google_project.this : p.auto_create_network == false && p.deletion_policy == "PREVENT"])
    error_message = "No project gets a default network, and none can be deleted by Terraform."
  }
}

# apply: the binding's member embeds the pool's name, only known after apply.
run "pipeline" {
  command = apply

  assert {
    condition     = google_iam_workload_identity_pool_provider.github.attribute_condition == "assertion.repository_owner_id == \"288264678\""
    error_message = "The pool must accept jay-withers tokens only."
  }

  assert {
    condition     = endswith(google_service_account_iam_member.pipeline_federation.member, "/subject/repo:jay-withers@288264678/gcp-landingzone@1467951828:environment:apply")
    error_message = "The apply identity must trust the main-only apply environment alone."
  }

  assert {
    condition     = !contains(keys(google_folder_iam_member.pipeline), "roles/owner") && !contains(keys(google_folder_iam_member.pipeline), "roles/resourcemanager.projectCreator")
    error_message = "The pipeline identity must not be able to own or create projects."
  }

  assert {
    condition = length(setintersection(keys(google_folder_iam_member.pipeline), [
      "roles/iam.serviceAccountAdmin",
      "roles/iam.roleAdmin",
      "roles/resourcemanager.projectIamAdmin",
      "roles/iam.securityAdmin",
    ])) == 0
    error_message = "The pipeline identity must not be able to create, bind or grant to identities in the apps folder."
  }

  assert {
    condition     = google_storage_bucket_iam_member.pipeline_state.condition[0].expression == "resource.name.startsWith(\"projects/_/buckets/jaywithers-tfstate/objects/gcp-landingzone/\")"
    error_message = "The pipeline identity reaches its own state prefix only."
  }
}

run "apps" {
  command = apply

  assert {
    condition     = google_service_account.app_deploy["health"].project == "jaywithers-health-dev" && google_service_account.app_deploy["health"].account_id == "health-deploy"
    error_message = "health's deploy identity lives in its own project."
  }

  assert {
    condition     = endswith(google_service_account_iam_member.app_deploy_federation["health"].member, "/subject/repo:jay-withers@288264678/health@1377247331:environment:dev")
    error_message = "health's deploy identity trusts its dev environment's subject alone."
  }

  assert {
    condition     = endswith(google_service_account_iam_member.app_deploy_federation["finances"].member, "/subject/repo:jay-withers@288264678/finances@1378468658:environment:dev") && google_service_account.app_deploy["finances"].project == "jaywithers-finances-dev"
    error_message = "finances' deploy identity lives in its own project and trusts its dev environment's subject alone."
  }

  assert {
    condition     = google_storage_bucket_iam_member.consumer_state["health"].condition[0].expression == "resource.name.startsWith(\"projects/_/buckets/jaywithers-tfstate/objects/health/\")"
    error_message = "health's pipeline reaches health/ only."
  }

  assert {
    condition     = google_storage_bucket_iam_member.consumer_state["health"].member == "serviceAccount:health-deploy@jaywithers-health-dev.iam.gserviceaccount.com"
    error_message = "health's state grant goes to its deploy identity."
  }

  assert {
    condition     = alltrue([for k, g in google_project_iam_member.app_deploy : g.project == "jaywithers-${split("/", k)[0]}-dev"])
    error_message = "An app's deploy identity holds roles on its own project only."
  }

  assert {
    condition     = !anytrue([for k, g in google_project_iam_member.app_deploy : contains(["roles/owner", "roles/editor", "roles/resourcemanager.projectIamAdmin", "roles/iam.serviceAccountAdmin", "roles/iam.securityAdmin"], g.role)])
    error_message = "An app's deploy identity never holds owner, editor, project IAM admin, or anything that sets a service account's IAM."
  }

  assert {
    condition     = !contains(google_project_iam_custom_role.app_service_accounts["health"].permissions, "iam.serviceAccounts.setIamPolicy")
    error_message = "The deploy identity must not be able to change any service account's trust, its own included."
  }

  assert {
    condition     = google_iam_deny_policy.no_bucket_delete["health"].rules[0].deny_rule[0].denied_permissions == tolist(["storage.googleapis.com/buckets.delete"])
    error_message = "Buckets in an app project can't be deleted while the deny policy stands."
  }
}

run "health_only_calls_models" {
  command = apply

  assert {
    condition     = google_project_iam_custom_role.model_caller.permissions == toset(["aiplatform.endpoints.predict"]) && google_project_iam_custom_role.model_caller.project == "jaywithers-health-dev"
    error_message = "The model caller role calls models and does nothing else, in health's project."
  }

  assert {
    condition     = google_project_iam_member.health_model_caller.member == "serviceAccount:health@jaywithers-health-dev.iam.gserviceaccount.com" && google_project_iam_member.health_model_caller.project == "jaywithers-health-dev" && google_project_iam_member.health_model_caller.role == "projects/jaywithers-health-dev/roles/modelCaller"
    error_message = "Only health's runtime account gets it, on its own project."
  }

  assert {
    condition     = toset([for k, s in google_project_service.this : k if s.service == "aiplatform.googleapis.com"]) == toset(["health/aiplatform.googleapis.com", "ai/aiplatform.googleapis.com"])
    error_message = "Vertex AI is on in the ai project, and in health's until it has moved."
  }
}

run "shared_ai" {
  command = apply

  assert {
    condition     = google_project_iam_custom_role.ai_caller.permissions == toset(["aiplatform.endpoints.predict"]) && google_project_iam_custom_role.ai_caller.project == "jaywithers-ai"
    error_message = "The AI caller role calls models and does nothing else, in the ai project."
  }

  assert {
    condition = { for k, g in google_project_iam_member.ai_caller : k => g.member } == {
      health     = "serviceAccount:health@jaywithers-health-dev.iam.gserviceaccount.com"
      repo-agent = "principalSet://iam.googleapis.com/projects/123456789/locations/global/workloadIdentityPools/aws-account/attribute.aws_role/repoagent-dev-function"
    }
    error_message = "Only the named apps' own runtime identities may call models."
  }

  assert {
    condition     = alltrue([for g in google_project_iam_member.ai_caller : g.role == "projects/jaywithers-ai/roles/aiCaller" && g.project == "jaywithers-ai"])
    error_message = "An AI caller holds the one-permission role, in the ai project."
  }

  assert {
    condition     = google_iam_workload_identity_pool_provider.aws.aws[0].account_id == "346899848944" && google_iam_workload_identity_pool_provider.aws.workload_identity_pool_id == "aws-account"
    error_message = "The AWS pool trusts the estate's account, apart from the GitHub pool."
  }

  assert {
    condition     = google_iam_workload_identity_pool_provider.aws.attribute_condition == "assertion.arn.startsWith('arn:aws:sts::346899848944:assumed-role/')" && google_iam_workload_identity_pool_provider.aws.attribute_mapping["attribute.aws_role"] == "assertion.arn.extract('assumed-role/{role}/')"
    error_message = "Only an assumed role in the estate's account signs in, matched on its own name."
  }
}

run "ai_project_holds_no_data" {
  command = plan

  variables {
    projects = {
      platform = {
        project_id     = "jaywithers-platform"
        name           = "platform"
        in_apps_folder = false
        services       = []
      }
      health        = { project_id = "jaywithers-health-dev", name = "health", services = [] }
      finances      = { project_id = "jaywithers-finances-dev", name = "finances", services = [] }
      observability = { project_id = "jaywithers-observability-dev", name = "observability", services = [] }
      ai            = { project_id = "jaywithers-ai", name = "shared-ai", services = ["firestore.googleapis.com"] }
    }
  }

  expect_failures = [var.projects]
}

run "app_not_in_ai" {
  command = plan

  variables {
    apps = {
      intruder = {
        project = "ai"
        subject = "repo:jay-withers@288264678/x@1:environment:dev"
      }
    }
  }

  expect_failures = [var.apps]
}

run "ai_caller_needs_an_identity" {
  command = plan

  variables {
    ai_callers = { neither = {} }
  }

  expect_failures = [var.ai_callers]
}

run "ai_caller_role_is_a_name" {
  command = plan

  variables {
    ai_callers = { arn = { aws_role = "arn:aws:iam::346899848944:role/x" } }
  }

  expect_failures = [var.ai_callers]
}

run "ai_caller_needs_one_identity" {
  command = plan

  variables {
    ai_callers = {
      both = {
        service_account = "a@b.iam.gserviceaccount.com"
        aws_role        = "role"
      }
    }
  }

  expect_failures = [var.ai_callers]
}

run "observability" {
  command = apply

  assert {
    condition     = google_logging_project_bucket_config.estate.project == "jaywithers-observability-dev" && google_logging_project_bucket_config.estate.location == "europe-west1" && google_logging_project_bucket_config.estate.retention_days == 30
    error_message = "The log store is a 30-day bucket in the observability project, in the one region."
  }

  assert {
    condition     = google_logging_folder_sink.estate.include_children && google_logging_folder_sink.estate.filter == null
    error_message = "The folder sink takes every app project's logs."
  }

  assert {
    condition     = alltrue([for g in google_project_iam_member.estate_sink : g.project == "jaywithers-observability-dev" && g.role == "roles/logging.bucketWriter"])
    error_message = "The sinks may only write to the observability project's buckets."
  }

  assert {
    condition     = toset(keys(google_project_iam_member.event_writer)) == toset(["finances", "health", "observability"]) && alltrue([for g in google_project_iam_member.event_writer : g.role == "roles/logging.logWriter" && g.project == "jaywithers-observability-dev"])
    error_message = "Every app pipeline may write events, and nothing more."
  }

  assert {
    condition     = toset(keys(google_monitoring_monitored_project.this)) == toset(["ai", "finances", "health", "platform"])
    error_message = "The metrics scope covers every other project."
  }

  assert {
    condition     = google_bigquery_dataset_iam_member.billing_reader.member == "serviceAccount:observability-deploy@jaywithers-observability-dev.iam.gserviceaccount.com"
    error_message = "Only the observability pipeline reads the billing export."
  }
}

run "observability_cannot_touch_the_log_bucket" {
  command = plan

  assert {
    condition     = !contains(keys(google_project_iam_member.app_deploy), "observability/roles/logging.configWriter") && contains(keys(google_project_iam_member.app_deploy), "health/roles/logging.configWriter")
    error_message = "The observability pipeline must not be able to change logging in the project holding the estate's logs."
  }
}

run "observability_app_only_reads" {
  command = apply

  assert {
    condition = alltrue([for m in [
      google_logging_log_view_iam_member.app.member,
      google_project_iam_member.app_metrics.member,
      google_folder_iam_member.app_run.member,
    ] : m == "serviceAccount:observability-app@jaywithers-observability-dev.iam.gserviceaccount.com"])
    error_message = "The three reads go to the dashboard's runtime account."
  }

  assert {
    condition     = google_logging_log_view_iam_member.app.role == "roles/logging.viewAccessor" && google_project_iam_member.app_metrics.role == "roles/monitoring.viewer" && google_folder_iam_member.app_run.role == "roles/run.viewer"
    error_message = "The dashboard gets viewer roles only."
  }
}

run "adopt_unmanaged_constraint" {
  command = plan

  variables {
    org_policies_to_adopt = ["iam.disableServiceAccountKeyCreation"]
  }

  expect_failures = [var.org_policies_to_adopt]
}

run "bootstrap_prefix_is_reserved" {
  command = plan

  variables {
    apps = {
      bootstrap = {
        project = "health"
        subject = "repo:jay-withers@288264678/some-repo@1:environment:dev"
      }
    }
  }

  expect_failures = [var.apps]
}

run "app_not_in_platform" {
  command = plan

  variables {
    apps = {
      someapp = {
        project = "platform"
        subject = "repo:jay-withers@288264678/some-repo@1:environment:dev"
      }
    }
  }

  expect_failures = [var.apps]
}
