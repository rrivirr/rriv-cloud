terraform {
  required_version = ">= 1.12.1"
  required_providers {
    digitalocean = {
      source  = "digitalocean/digitalocean"
      version = "2.47.0"
    }
  }

  # Pass with:
  #   terraform init -backend-config=../../../../envs/backend-management.hcl \
  #                  -backend-config=key=management-dns.tfstate
  backend "s3" {}
}

provider "digitalocean" {
  alias = "management-sfo2"
  token = var.do_token
}

provider "digitalocean" {
  alias = "dev-sfo2"
  token = var.dev_do_token
}

provider "digitalocean" {
  alias = "staging-sfo2"
  token = var.staging_do_token
}

provider "digitalocean" {
  alias = "prod-sfo2"
  token = var.prod_do_token
}
