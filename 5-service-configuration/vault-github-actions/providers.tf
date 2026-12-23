terraform {
  required_version = ">= 1.12.1"
  required_providers {
    vault = {
      source  = "hashicorp/vault"
      version = ">= 5.0.0"
    }
  }

  # Pass with:
  #   terraform init -backend-config=../../envs/backend-<env>.hcl \
  #                  -backend-config=key=5-vault-github-actions.tfstate
  backend "s3" {}
}

provider "vault" {
  address = var.env == "prod" ? "https://vault.rriv.org:8200" : "https://vault.${var.env}.rriv.org:8200"
  token   = var.vault_token
}
