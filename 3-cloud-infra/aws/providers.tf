terraform {
  required_version = ">= 1.12.1"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">=5.0"
    }
  }

  # Pass with:
  #   terraform init -backend-config=../../envs/backend-<env>.hcl \
  #                  -backend-config=key=3-cloud-infra-aws.tfstate
  backend "s3" {}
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
