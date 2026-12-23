terraform {
  required_version = ">= 1.12.1"
  required_providers {
    digitalocean = {
      source  = "digitalocean/digitalocean"
      version = "2.53.0"
    }
    aws = {
      source  = "hashicorp/aws"
      version = ">=5.0"
    }
  }

  # Pass with:
  #   terraform init -backend-config=../../envs/backend-<env>.hcl \
  #                  -backend-config=key=1-security-foundation.tfstate
  backend "s3" {}
}

provider "digitalocean" {
  token = var.do_token
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      environment = var.env
      account     = "rriv-${var.env}"
      iac         = "terraform"
      repo        = "github.com/rrivirr/rriv-cloud"
      region      = var.aws_region
    }
  }
}
