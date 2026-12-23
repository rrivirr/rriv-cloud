variable "env" {
  description = "Environment name (dev, staging, prod)"
  type        = string
}

variable "vault_token" {
  description = "Temporary terraform-admin Vault token from 2-security-services/scripts/vault-bootstrap.sh or vault-token.sh"
  type        = string
  sensitive   = true
}
