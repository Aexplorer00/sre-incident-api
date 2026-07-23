variable "aws_region" {
  description = "AWS region to deploy into"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Base name for all resources"
  type        = string
  default     = "sre-incident-api"
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "prod"
}

variable "github_repo" {
  description = "GitHub repo in format 'owner/repo-name' (used in OIDC trust policy)"
  type        = string
  default     = "*explorer00/sre-incident-api"  # ← Wildcard handles A vs a
}
