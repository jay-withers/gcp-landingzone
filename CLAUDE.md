# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this repo does

Terraform for the jay-withers Google Cloud foundations, the counterpart of
azure-landingzone: org policy, the `apps` folder and projects, the Terraform
state bucket, the GitHub Actions identity pool, this repo's apply identity and
the budget. It's a monorepo with one root module per component under
`terraform/<component>/`, each with its own committed `terraform.tfvars` and
its own state: `bootstrap`, applied by hand, and `foundation`, applied by
`cd-terraform`. The README covers the why and the first apply.

## Layout and conventions

- Copied from azure-landingzone: `COMPONENTS` in the Makefile, the
  `check-component` guard, `make test` across every component, and the
  per-component tflint/checkov scripts. Re-copy rather than diverge.
- `scripts/check-tf-standards.sh` is template-repo-terraform-root's, verbatim.
  `locals`/`variable`/`output`/`data` go in matching files, and
  `terraform`/`provider` in `versions.tf`.
- Lock files carry hashes for linux_amd64, linux_arm64 and darwin_arm64
  (`make lock C=<component>`). CI runs amd64, and a missing hash fails
  pre-commit there.
- Tests mock the google provider. Mocks generate random strings, and IAM
  members are validated even against a mock, so a test that applies sets
  realistic `mock_resource` defaults (see `bootstrap/tests`). To give one
  instance different values, use a **file-level** `override_resource`: one
  inside a `run` block didn't reach other resources' references to it.

## bootstrap: keep these true

- **It is never applied from CI.** That's why the pipeline identity lives
  here: no pipeline apply can remove or re-scope the identity it runs as.
- **Its state is in the bucket it creates, under `bootstrap/`**, deliberately
  unlike azure-landingzone's local state (decided 2026-11-23). The bucket's
  `prevent_destroy` and soft delete cover the destroy-deletes-its-own-state
  risk. Never put it under `gcp-landingzone/`, the pipeline's prefix. A fresh
  organization applies with a gitignored `backend_override.tf` forcing local
  state, then `terraform init -migrate-state`.
- **The pipeline identity never gets organization-level roles.** Org policy,
  folders, projects and billing stay with a person. It can read the `apps`
  folder, run the platform project's Artifact Registry, and write its own
  `gcp-landingzone/` state prefix: nothing that creates, binds or grants to
  an identity, so no CI apply can reach an app's deploy identity or state.
  A new grant for it is a decision for the user, not a fix for a permission
  error.
- **Each app's deploy identity is here too** (`apps`, `main.apps.tf`), not in
  a pipeline-applied component: it's privileged, and it holds the app's
  state prefix. A service account (not the bare GitHub principal) because a
  Cloud Run domain mapping's creator must be a Search Console owner, and only
  an email can be one. Its roles (`local.app_deploy_roles`) stop at its own
  project and never include owner, editor, project IAM admin or
  `serviceAccountAdmin`: its runtime accounts come from a custom role without
  `setIamPolicy`, so it can't widen any account's trust, its own included.
- **Stores of record are protected by an IAM deny policy, not a role gap.**
  `no-bucket-delete` on every app project denies `buckets.delete` to
  everyone, owners included, so an identity that can grant itself
  storage.admin still can't delete one. To delete a bucket, a person removes
  the policy here first. Applying it needs `roles/iam.denyAdmin`.
- **The domain restriction (`iam.allowedPolicyMemberDomains`) is lifted per
  project, never for the organization.** A project is exempt only if it's in
  `public_invoker_projects`, because it serves a public Cloud Run service.
- **The `ai` project never holds data**, a bucket least of all, and an
  `ai_callers` entry grants one permission there. A model call can name a
  file in its own project, and Google may read it as itself, not the caller.
  That's why this isn't the platform project (decided 2026-12-28), which holds
  every app's Terraform state. Callers use the `eu` endpoint only, which the
  role can't enforce: `global` may process a prompt anywhere.
- **The platform project is created with gcloud and imported, never created
  by Terraform.** Personal credentials need a quota project before anything
  else can be planned. Resources on the `google.platform` alias, which bills
  calls to that project, also depend on `google_project_service.this`.
  Making projects wait for the org policies creates a cycle.
- **Tests can't import through a mock provider**, so the tests override the
  imported platform project (`override_resource`).
- `deletion_policy = "PREVENT"` on projects, `deletion_protection` on the
  folder, `prevent_destroy` on the state bucket. Don't remove them to make
  a destroy work.

## foundation: keep these true

- **It's applied by `cd-terraform` only** (on a manual run; a merge plans and
  opens a `terraform-pending` issue), as the pipeline identity in the
  main-only `apply` environment, with `cloud: gcp` and
  `environment-files: false`. Its backend is complete in `versions.tf`
  (`gcp-landingzone/foundation`) and its values are in `terraform.tfvars`.
- **It must fit inside the pipeline identity's grants**: Artifact Registry on
  the platform project, read on the `apps` folder, its own state prefix. A
  resource that needs more belongs in bootstrap, or is a grant for the user
  to decide, never one added to make an apply pass.
- **Readers are Cloud Run service agents**
  (`service-<number>@serverless-robot-prod`), not runtime service accounts:
  the agent pulls the image. Each app's `<app>-deploy` account reads too,
  because Cloud Run checks the deployer can read the image. Each reader's project number comes from
  `data.google_project`, so its project must be in the `apps` folder.
- **The proxy has no upstream credentials.** Every image it proxies is
  public on ghcr.io; a private one needs a Secret Manager token and a grant
  for it, a decision for the user.
- **A component added here** joins `COMPONENTS`, `ci-terraform.yml`, a job
  in `cd-terraform.yml` and `schedule-drift.yml`, and the unlock workflow's
  options.

## Commit messages

Conventional Commits, enforced by commitlint. `no-commit-to-branch` blocks
direct commits to `main`.

## Repo settings

Managed by jay-withers/github-repos (`var.repos["gcp-landingzone"]`), not
here.

## Decisions not to re-litigate

Changes considered and declined, one line each: what, why not, and what
would change the answer. Reviews read this first, so they don't propose
them again.

- None yet.
