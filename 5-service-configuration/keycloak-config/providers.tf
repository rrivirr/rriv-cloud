terraform {
  required_version = ">= 1.12.1"
  required_providers {
    keycloak = {
      source  = "mrparkers/keycloak"
      version = ">= 4.0.0"
    }
  }

  # Pass with:
  #   terraform init -backend-config=../../envs/backend-<env>.hcl \
  #                  -backend-config=key=5-keycloak-config.tfstate
  backend "s3" {}
}

provider "keycloak" {
  client_id     = "terraform"
  client_secret = var.keycloak_client_secret
  url           = var.env == "prod" ? "https://auth.rriv.org" : "https://auth.${var.env}.rriv.org"
}
