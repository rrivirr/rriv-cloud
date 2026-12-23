variable "env" {
  description = "Environment name (dev, staging, prod)"
  type        = string
}

variable "do_region" {
  description = "DigitalOcean region (used for the Kubernetes context and Vault KV tags)"
  type        = string
  default     = "sfo2"
}

variable "vault_token" {
  description = "Temporary terraform-admin Vault token from 2-security-services/scripts/vault-bootstrap.sh or vault-token.sh"
  type        = string
  sensitive   = true
}

variable "do_token_rriv_cert_manager" {
  description = "DigitalOcean API token scoped for domain read/update, stored in Vault for cert-manager"
  type        = string
  sensitive   = true
}

variable "do_registry_auth_token" {
  description = "DigitalOcean Container Registry authentication token"
  type        = object({})
  sensitive   = true
  default     = {}
}

variable "firmware_signing" {
  description = "Enable the GitHub Actions OIDC Vault auth backend/policy for firmware signing (prod only)"
  type        = bool
  default     = false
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
  description = "Spaces access key for reading cloud-infra state"
  type        = string
  sensitive   = true
}

variable "spaces_secret_access_key" {
  description = "Spaces secret key for reading cloud-infra state"
  type        = string
  sensitive   = true
}
