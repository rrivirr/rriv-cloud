terraform {
  required_version = ">= 1.12.1"
  required_providers {
    openfga = {
      source  = "openfga/openfga"
      version = ">=0.4.0"
    }
  }

  # Pass with:
  #   terraform init -backend-config=../../envs/backend-<env>.hcl \
  #                  -backend-config=key=5-openfga-config.tfstate
  backend "s3" {}
}

# Run:
#   kubectl port-forward svc/rriv-openfga 8080:8080 8081:8081
# against the rriv cluster before applying this stack.
provider "openfga" {
  api_url = var.openfga_api_url
}
