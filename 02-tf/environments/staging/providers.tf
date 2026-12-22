terraform {
  required_version = ">= 1.12.1"
  required_providers {
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = ">= 2.37.0"
    }
    vault = {
      source  = "hashicorp/vault"
      version = ">= 5.0.0"
    }
    keycloak = {
      source  = "mrparkers/keycloak"
      version = ">= 4.0.0"
    }
  }

  # See backend.hcl.example
  # Use the backend file with the command:
  # terraform init -backend-config=backend.hcl

  backend "s3" {
    bucket = "rriv-cloud-staging"
    key    = "backend.tfstate"
    endpoints = {
      s3 = "https://sfo2.digitaloceanspaces.com"
    }

    region = "us-east-1"
    skip_region_validation      = true
    skip_credentials_validation = true
    skip_requesting_account_id  = true
    skip_metadata_api_check     = true
    skip_s3_checksum            = true
  }
}

provider "kubernetes" {
  alias         = "staging-sfo2-k8s-rriv"
  config_path    = module.cloud_infra.rriv_cluster_kubeconfig_path
  config_context = "do-${local.do_region}-rriv-${local.env}"
}

provider "vault" {
  alias   = "staging-sfo2-vault"
  address = "https://vault.${local.env}.rriv.org:8200"
  token   = var.vault_token
}

provider "keycloak" {
  alias         = "staging-sfo2-keycloak"
  client_id     = "terraform" # Create this from Keycloak admin console upon initial login
  client_secret = var.keycloak_client_secret # Create this from Keycloak admin console upon initial login
  url           = "https://auth.${local.env}.rriv.org"
}