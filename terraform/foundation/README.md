# foundation

The shared pieces app projects use, in the platform project. Applied by
`cd-terraform` as the pipeline identity, so it holds nothing that needs more
than that identity's grants (bootstrap's `main.pipeline.tf`).

- **ghcr.io proxy** (`main.tf`): Artifact Registry remote repository `ghcr`
  in europe-west1, a pull-through cache of `https://ghcr.io`. Cloud Run can't
  pull from ghcr.io directly, so an app's image
  `ghcr.io/jay-withers/<app>:<tag>` runs as
  `europe-west1-docker.pkg.dev/jaywithers-platform/ghcr/jay-withers/<app>:<tag>`
  (the `repository` output plus the ghcr.io path). The images are public, so
  it has no upstream credentials. Cached images are deleted after
  `cleanup_after_days` (30); the next pull fetches them again.
- **Readers**: each project in `readers` gets Artifact Registry Reader
  on the proxy for its Cloud Run service agent
  (`service-<project number>@serverless-robot-prod.iam.gserviceaccount.com`),
  the identity that pulls a service's image. Add an app's project there before
  it deploys from the proxy.

State: `gs://jaywithers-tfstate/gcp-landingzone/foundation`.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.9 |
| <a name="requirement_google"></a> [google](#requirement\_google) | ~> 8.0 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_google"></a> [google](#provider\_google) | ~> 8.0 |

## Modules

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [google_artifact_registry_repository.ghcr](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/artifact_registry_repository) | resource |
| [google_artifact_registry_repository_iam_member.deployer](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/artifact_registry_repository_iam_member) | resource |
| [google_artifact_registry_repository_iam_member.reader](https://registry.terraform.io/providers/hashicorp/google/latest/docs/resources/artifact_registry_repository_iam_member) | resource |
| [google_project.reader](https://registry.terraform.io/providers/hashicorp/google/latest/docs/data-sources/project) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_cleanup_after_days"></a> [cleanup\_after\_days](#input\_cleanup\_after\_days) | Cached images older than this are deleted. ghcr.io keeps the originals, so a deleted one is fetched again on the next pull. | `number` | `30` | no |
| <a name="input_labels"></a> [labels](#input\_labels) | Extra labels merged onto every labelled resource. | `map(string)` | `{}` | no |
| <a name="input_platform_project"></a> [platform\_project](#input\_platform\_project) | Project ID of bootstrap's platform project, which holds the proxy. | `string` | n/a | yes |
| <a name="input_readers"></a> [readers](#input\_readers) | Apps that pull through the proxy, by their Cloud Run service agent and `<app>-deploy` account: app name => project ID. Each must be readable by the pipeline identity (in the apps folder). | `map(string)` | `{}` | no |
| <a name="input_region"></a> [region](#input\_region) | Where the proxy lives: the region Cloud Run pulls from, so pulls stay in-region. | `string` | `"europe-west1"` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_readers"></a> [readers](#output\_readers) | Each reader's Cloud Run service agent, granted artifactregistry.reader on the proxy. |
| <a name="output_repository"></a> [repository](#output\_repository) | The proxy's path: an image `ghcr.io/<owner>/<name>:<tag>` is pulled as `<this>/<owner>/<name>:<tag>`. |
<!-- END_TF_DOCS -->
