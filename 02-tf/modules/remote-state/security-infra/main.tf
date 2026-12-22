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
  description = "Spaces access key for reading security-infra state"
  type        = string
  sensitive   = true
}

variable "spaces_secret_access_key" {
  description = "Spaces secret key for reading security-infra state"
  type        = string
  sensitive   = true
}

variable "foundation_state_key" {
  description = "State key of the 1a-security-foundation stack"
  type        = string
  default     = "1-security-foundation.tfstate"
}

variable "vault_prereqs_state_key" {
  description = "State key of the 1b-vault-prereqs stack"
  type        = string
  default     = "1-vault-prereqs.tfstate"
}

data "terraform_remote_state" "security_foundation" {
  backend = "s3"

  config = {
    bucket         = var.state_bucket
    key            = var.foundation_state_key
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

data "terraform_remote_state" "vault_prereqs" {
  backend = "s3"

  config = {
    bucket         = var.state_bucket
    key            = var.vault_prereqs_state_key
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

output "vpc_id" {
  value = data.terraform_remote_state.security_foundation.outputs.vpc_id
}

output "vault_cluster_kubeconfig" {
  value     = data.terraform_remote_state.security_foundation.outputs.vault_cluster_kubeconfig
  sensitive = true
}

output "vault_cluster_kubeconfig_path" {
  value = data.terraform_remote_state.security_foundation.outputs.vault_cluster_kubeconfig_path
}

output "do_api_key_secret_arn" {
  value = data.terraform_remote_state.security_foundation.outputs.do_api_key_secret_arn
}

output "do_dns_api_token" {
  value     = data.terraform_remote_state.vault_prereqs.outputs.do_dns_api_token
  sensitive = true
}
