terraform {
  required_version = ">= 1.12.1"
  # See backend.hcl.example
  # Use the backend file with the command:
  # terraform init -backend-config=backend.hcl

  backend "s3" {
    bucket = "rriv-cloud-prod" 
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
    use_path_style             = true
  }
}
