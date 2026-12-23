variable "do_token" {
  type        = string
  description = "DigitalOcean API token"
}

variable "do_registry_auth_token" {
  description = "DigitalOcean Container Registry authentication token"
  sensitive   = true
  type        = object({})
  default = {}
}

variable "do_github_actions_api_key" {
  type        = string
  description = "DigitalOcean API key for GitHub Actions"
  sensitive   = true
  default     = ""
}

variable "do_token_rriv_cert_manager" {
  type        = string
  description = "DigitalOcean API token scoped for domain read/update only. Used by rriv cluster for creating cert-manager resources"
}

variable "vault_iam_user_access_key_secret_name" {
  type        = string
  description = "The name of the AWS Secrets Manager secret that stores the Vault IAM user access keys"
  default     = "rriv-staging-vault-user-access-keys"
}

variable "vault_kms_key_alias" {
  type        = string
  description = "The alias of the KMS key used for Vault"
  default     = "alias/rriv-staging-vault"
}

variable "aws_region" {
  type        = string
  description = "AWS region for resources"
  default     = "us-west-1"
}

variable "vault_token" {
  description = "Terraform admin temporary token from 2-security-services/scripts/vault-bootstrap.sh or vault-token.sh"
  type        = string
}

variable "keycloak_client_secret" {
  description = "Keycloak client secret for Terraform. Get this from Keycloak admin console upon initial login"
  type        = string
  sensitive   = true
  default     = ""
}


variable "state_bucket" {
  description = "Spaces bucket holding the Terraform state"
  type        = string
  default     = "rriv-cloud-staging"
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
  description = "Spaces access key for reading the security-infra state"
  type        = string
  sensitive   = true
}

variable "spaces_secret_access_key" {
  description = "Spaces secret key for reading the security-infra state"
  type        = string
  sensitive   = true
}
