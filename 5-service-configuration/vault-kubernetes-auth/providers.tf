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
  }

  # Pass with:
  #   terraform init -backend-config=../../envs/backend-<env>.hcl \
  #                  -backend-config=key=5-vault-kubernetes-auth.tfstate
  backend "s3" {}
}

provider "kubernetes" {
  config_path    = module.cloud_infra.rriv_cluster_kubeconfig_path
  config_context = "do-${var.do_region}-rriv-${var.env}"
}

provider "vault" {
  address = var.env == "prod" ? "https://vault.rriv.org:8200" : "https://vault.${var.env}.rriv.org:8200"
  token   = var.vault_token
}
