variable "org_id" {
  type        = string
  description = "Numeric ID of the jaywithers.uk organization (Cloud Identity Free). Console: the project picker, or IAM & Admin -> Settings."

  validation {
    condition     = can(regex("^[0-9]+$", var.org_id))
    error_message = "org_id is the numeric organization ID, not the domain."
  }
}

variable "billing_account" {
  type        = string
  description = "Billing account every project is linked to, and the budget watches."

  validation {
    condition     = can(regex("^[0-9A-F]{6}-[0-9A-F]{6}-[0-9A-F]{6}$", var.billing_account))
    error_message = "billing_account looks like 012345-6789AB-CDEF01."
  }
}

variable "region" {
  type        = string
  description = "The one region anything is created in. europe-west1 because Cloud Run domain mappings exist there and not in europe-west2."
  default     = "europe-west1"
}

variable "allowed_locations" {
  type        = list(string)
  description = "gcp.resourceLocations' allowed values. Global resources (IAM, the identity pool, budgets) are not subject to it."
  default     = ["in:europe-west1-locations"]
}

variable "projects" {
  type = map(object({
    project_id = string
    name       = string
    # Under the `apps` folder, where the pipeline identity's grants stop.
    in_apps_folder = optional(bool, true)
    services       = list(string)
  }))
  description = <<-DESCRIPTION
    Projects, keyed by a short name other components use. `platform` is
    required: it holds the state bucket, the identity pools, the pipeline
    identity and foundation's Artifact Registry proxy. So is `ai`, the shared AI,
    which must never hold data (main.ai.tf). Otherwise one project per app,
    the GCP counterpart of a resource group per app.

    `project_id` is global and permanent: a deleted project holds its ID for
    30 days and it can never be reused after that.
  DESCRIPTION

  validation {
    condition     = length(setsubtract(["platform", "ai"], keys(var.projects))) == 0
    error_message = "projects must contain platform and ai entries."
  }

  validation {
    condition = length(setsubtract(try(var.projects["ai"].services, []), [
      "aiplatform.googleapis.com",
      "cloudresourcemanager.googleapis.com",
      "iam.googleapis.com",
      "logging.googleapis.com",
      "monitoring.googleapis.com",
      "serviceusage.googleapis.com",
    ])) == 0
    error_message = "The ai project must hold no data, so it gets no API that stores any: a model call can name a file in its own project."
  }

  validation {
    condition     = alltrue([for p in values(var.projects) : can(regex("^[a-z][a-z0-9-]{4,28}[a-z0-9]$", p.project_id))])
    error_message = "project_id must be 6-30 lowercase letters, digits or hyphens, starting with a letter."
  }
}

variable "public_invoker_projects" {
  type        = set(string)
  description = "Keys of projects exempt from iam.allowedPolicyMemberDomains, so a Cloud Run service there can grant allUsers the invoker role. Each such app's passcode gate is its front door, not IAM."
  default     = []
}

variable "org_policies_to_adopt" {
  type        = set(string)
  description = "Constraints already set on the organization when bootstrap first runs (Google sets several on every new organization), imported rather than created. Check with `gcloud org-policies list --organization=<org_id>`. Empty after the first apply has adopted them."
  default     = []

  validation {
    # Caught here rather than as a failed import midway through the first apply.
    condition     = alltrue([for c in var.org_policies_to_adopt : contains(keys(local.org_policies), c)])
    error_message = "Every entry in org_policies_to_adopt must be a constraint in local.org_policies (locals.tf)."
  }
}

variable "github_owner_id" {
  type        = string
  description = "GitHub's numeric ID for the jay-withers account. The pool trusts tokens from this owner only."
}

variable "pipeline_identity" {
  type = object({
    subject = string
  })
  description = <<-DESCRIPTION
    This repo's CI apply identity (main.pipeline.tf). `subject` is the OIDC
    subject of the `apply` GitHub environment, in the immutable form the repo
    issues: `repo:jay-withers@<owner id>/gcp-landingzone@<repo id>:environment:apply`.
  DESCRIPTION

  validation {
    condition     = can(regex("^repo:[^/]+@[0-9]+/[^/]+@[0-9]+:environment:apply$", var.pipeline_identity.subject))
    error_message = "subject must be the immutable form, for the apply environment."
  }
}

variable "apps" {
  type = map(object({
    project = string
    subject = string
  }))
  description = <<-DESCRIPTION
    Each app deployed from its own repo's pipeline, keyed by the app's name,
    which is also its state prefix (`prefix = "<key>/<env>"` in its gcs
    backend). `project` is its key in var.projects (an app project, in the
    apps folder). `subject` is the GitHub environment its pipeline plans,
    applies and deploys in, immutable form:
    `repo:jay-withers@<owner id>/<repo>@<repo id>:environment:<env>`.

    Each gets a `<key>-deploy` service account in its project, federated to
    that subject alone, holding local.app_deploy_roles on the project and its
    state prefix; and its project gets the deny policy against bucket
    deletion (main.apps.tf).
  DESCRIPTION
  default     = {}

  validation {
    condition     = alltrue([for a in values(var.apps) : can(regex("^repo:[^/]+@[0-9]+/[^/]+@[0-9]+:environment:[^:]+$", a.subject))])
    error_message = "Each subject must be the immutable repo:<owner>@<id>/<repo>@<id>:environment:<env> form."
  }

  validation {
    condition     = length(setintersection(keys(var.apps), ["gcp-landingzone", "bootstrap"])) == 0
    error_message = "gcp-landingzone/ is its apply identity's prefix (main.pipeline.tf), and bootstrap/ is bootstrap's own state, which only a person may reach."
  }

  validation {
    condition     = alltrue([for a in values(var.apps) : contains(keys(var.projects), a.project) ? var.projects[a.project].in_apps_folder : false])
    error_message = "Each app's project must be a project in var.projects inside the apps folder."
  }

  validation {
    condition     = !contains([for a in values(var.apps) : a.project], "ai")
    error_message = "No app deploys into the ai project: its pipeline's roles could put data there."
  }

  validation {
    condition     = alltrue([for k in keys(var.apps) : can(regex("^[a-z][a-z0-9-]{0,22}$", k))])
    error_message = "App keys are lowercase, start with a letter, and are at most 23 characters, so `<key>-deploy` is a valid service account ID."
  }
}

variable "observability_project" {
  type        = string
  description = "Key of the project holding the estate's log bucket, metrics scope and billing export."
  default     = "observability"

  validation {
    condition     = contains(keys(var.projects), var.observability_project)
    error_message = "observability_project must be a key in var.projects."
  }
}

variable "observability_app" {
  type        = string
  description = "Key in var.apps of the observability app, whose pipeline reads the billing export."
  default     = "observability"

  validation {
    condition     = contains(keys(var.apps), var.observability_app)
    error_message = "observability_app must be a key in var.apps."
  }
}

variable "state_bucket_name" {
  type        = string
  description = "The Terraform state bucket. Bucket names are global. Also written as a literal in versions.tf's backend block, which can't read variables: change both together."
}

variable "budget_amount" {
  type        = number
  description = "Monthly budget, in the billing account's own currency. Alerts at 50% and 100% of actual spend, and at 100% forecast."
  default     = 5

  validation {
    condition     = var.budget_amount > 0 && floor(var.budget_amount) == var.budget_amount
    error_message = "budget_amount must be a whole number above zero."
  }
}

variable "labels" {
  type        = map(string)
  description = "Extra labels merged onto every labelled resource."
  default     = {}
}

variable "aws_account_id" {
  type        = string
  description = "The estate's AWS account, whose roles in var.ai_callers may call models."

  validation {
    condition     = can(regex("^[0-9]{12}$", var.aws_account_id))
    error_message = "aws_account_id is 12 digits."
  }
}

variable "ai_callers" {
  type = map(object({
    service_account = optional(string)
    aws_role        = optional(string)
  }))
  description = <<-DESCRIPTION
    Each app allowed to call models in the ai project (main.ai.tf), keyed
    by its name. Give exactly one of: `service_account`, its Google service
    account's email, or `aws_role`, the name of the IAM role it runs as in
    var.aws_account_id.
  DESCRIPTION
  default     = {}

  validation {
    condition     = alltrue([for c in values(var.ai_callers) : (c.service_account == null) != (c.aws_role == null)])
    error_message = "Each AI caller has exactly one of service_account and aws_role."
  }

  validation {
    condition     = alltrue([for c in values(var.ai_callers) : can(regex("^[A-Za-z0-9+=,.@_-]+$", c.aws_role)) if c.aws_role != null])
    error_message = "aws_role is a role's name, not its ARN or a path."
  }
}
