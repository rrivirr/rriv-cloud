terraform {
  required_version = ">= 1.12.1"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">=5.0"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = ">= 2.37.0"
    }
  }

  # Pass with:
  #   terraform init -backend-config=../../envs/backend-<env>.hcl \
  #                  -backend-config=key=1-vault-prereqs.tfstate
  backend "s3" {}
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

provider "aws" {
  region = var.aws_region
}

provider "kubernetes" {
  host                   = data.terraform_remote_state.security_foundation.outputs.vault_cluster_hostname
  token                  = data.terraform_remote_state.security_foundation.outputs.vault_cluster_token
  cluster_ca_certificate = data.terraform_remote_state.security_foundation.outputs.vault_cluster_ca_certificate
}
