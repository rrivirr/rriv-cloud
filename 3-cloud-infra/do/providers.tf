terraform {
  required_version = ">= 1.12.1"
  required_providers {
    digitalocean = {
      source  = "digitalocean/digitalocean"
      version = "2.53.0"
    }
  }

  # Pass with:
  #   terraform init -backend-config=../../envs/backend-<env>.hcl \
  #                  -backend-config=key=3-cloud-infra-do.tfstate
  backend "s3" {}
}

provider "digitalocean" {
  token = var.do_token
}
