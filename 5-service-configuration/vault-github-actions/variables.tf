variable "env" {
  description = "Environment name (dev, staging, prod)"
  type        = string
}

variable "vault_token" {
  description = "Temporary terraform-admin Vault token from 2-security-services/scripts/vault-bootstrap.sh or vault-token.sh"
  type        = string
  sensitive   = true
}

variable "firmware_signing" {
  description = "Enable the GitHub Actions OIDC Vault auth backend/policy for firmware signing (prod only)"
  type        = bool
  default     = false
}

variable "firmware_repo" {
  description = "GitHub repository whose release workflow signs firmware"
  type        = string
  default     = "rrivirr@34754537/rriv-firmware@624187019"
}

variable "github_actions_vault_audience" {
  description = "Audience the workflow requests for its GitHub OIDC token (hashicorp/vault-action jwtGithubAudience)"
  type        = string
  default     = "rriv-vault"
}
