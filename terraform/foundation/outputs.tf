output "repository" {
  description = "The proxy's path: an image `ghcr.io/<owner>/<name>:<tag>` is pulled as `<this>/<owner>/<name>:<tag>`."
  value       = "${google_artifact_registry_repository.ghcr.location}-docker.pkg.dev/${google_artifact_registry_repository.ghcr.project}/${google_artifact_registry_repository.ghcr.repository_id}"
}

output "readers" {
  description = "Each reader's Cloud Run service agent, granted artifactregistry.reader on the proxy."
  value       = { for k, m in google_artifact_registry_repository_iam_member.reader : k => m.member }
}
