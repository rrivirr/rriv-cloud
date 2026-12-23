variable "env" {
  description = "Environment name (dev, staging, prod)"
  type        = string
}

variable "aws_region" {
  description = "AWS region for Keycloak bootstrap creds and GitHub Actions IAM"
  type        = string
  default     = "us-west-1"
}

variable "enable_github_actions" {
  description = "Create the AWS GitHub Actions OIDC role and policy (disabled in prod to match the existing setup)"
  type        = bool
  default     = true
}

variable "state_bucket" {
  description = "Spaces bucket holding the Terraform state"
  type        = string
}

variable "state_endpoint" {
  description = "Spaces S3 endpoint"
  type        = string
  default     = "https://sfo2.digitaloceanspaces.com"
}

variable "state_region" {
  description = "S3 region used by the Spaces backend"
  type        = string
  default     = "us-east-1"
}

variable "state_use_path_style" {
  description = "Use path-style addressing for Spaces"
  type        = bool
  default     = true
}

variable "spaces_access_key_id" {
  description = "Spaces access key for reading Layer 1 state"
  type        = string
  sensitive   = true
}

variable "spaces_secret_access_key" {
  description = "Spaces secret key for reading Layer 1 state"
  type        = string
  sensitive   = true
}
