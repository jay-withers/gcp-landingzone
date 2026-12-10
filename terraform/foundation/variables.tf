variable "platform_project" {
  type        = string
  description = "Project ID of bootstrap's platform project, which holds the proxy."
}

variable "region" {
  type        = string
  description = "Where the proxy lives: the region Cloud Run pulls from, so pulls stay in-region."
  default     = "europe-west1"
}

variable "readers" {
  type        = map(string)
  description = "Apps that pull through the proxy, by their Cloud Run service agent and `<app>-deploy` account: app name => project ID. Each must be readable by the pipeline identity (in the apps folder)."
  default     = {}
}

variable "cleanup_after_days" {
  type        = number
  description = "Cached images older than this are deleted. ghcr.io keeps the originals, so a deleted one is fetched again on the next pull."
  default     = 30

  validation {
    condition     = var.cleanup_after_days > 0 && floor(var.cleanup_after_days) == var.cleanup_after_days
    error_message = "cleanup_after_days must be a whole number above zero."
  }
}

variable "labels" {
  type        = map(string)
  description = "Extra labels merged onto every labelled resource."
  default     = {}
}
