variable "env" {
  description = "Environment name (dev, staging, prod)"
  type        = string
}

variable "aws_region" {
  description = "AWS region for the Vault IAM/KMS secrets"
  type        = string
  default     = "us-west-1"
}

variable "do_token" {
  description = "DigitalOcean API token for this environment"
  type        = string
  sensitive   = true
}

variable "do_token_rriv_cert_manager" {
  description = "DigitalOcean API token scoped for domain read/update only (cert-manager DNS challenges)"
  type        = string
  sensitive   = true
}

variable "vault_iam_user_access_key_secret_name" {
  description = "AWS Secrets Manager secret holding the Vault IAM user access keys"
  type        = string
}

variable "vault_kms_key_alias" {
  description = "Alias of the KMS key used to auto-unseal Vault"
  type        = string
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
  description = "Spaces access key for reading the security-foundation state"
  type        = string
  sensitive   = true
}

variable "spaces_secret_access_key" {
  description = "Spaces secret key for reading the security-foundation state"
  type        = string
  sensitive   = true
}

variable "foundation_state_key" {
  description = "State key of the 1a-security-foundation stack"
  type        = string
  default     = "1-security-foundation.tfstate"
}
