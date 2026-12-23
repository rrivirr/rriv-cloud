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
  description = "Spaces access key for reading vault-identities state"
  type        = string
  sensitive   = true
}

variable "spaces_secret_access_key" {
  description = "Spaces secret key for reading vault-identities state"
  type        = string
  sensitive   = true
}

variable "vault_identities_state_key" {
  description = "State key of the 5-vault-identities stack"
  type        = string
  default     = "5-vault-identities.tfstate"
}

data "terraform_remote_state" "vault_identities" {
  backend = "s3"

  config = {
    bucket         = var.state_bucket
    key            = var.vault_identities_state_key
    endpoints      = { s3 = var.state_endpoint }
    region         = var.state_region
    access_key     = var.spaces_access_key_id
    secret_key     = var.spaces_secret_access_key
    use_path_style = var.state_use_path_style

    skip_region_validation      = true
    skip_credentials_validation = true
    skip_requesting_account_id  = true
    skip_metadata_api_check     = true
    skip_s3_checksum            = true
  }
}

output "kat_password" {
  value     = data.terraform_remote_state.vault_identities.outputs.kat_password
  sensitive = true
}

output "zaven_password" {
  value     = data.terraform_remote_state.vault_identities.outputs.zaven_password
  sensitive = true
}

output "daniel_password" {
  value     = data.terraform_remote_state.vault_identities.outputs.daniel_password
  sensitive = true
}
