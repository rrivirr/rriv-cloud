module "cloud_infra_do" {
  source = "../../02-tf/modules/remote-state/cloud-infra-do"

  state_bucket             = var.state_bucket
  state_endpoint           = var.state_endpoint
  state_region             = var.state_region
  state_use_path_style     = var.state_use_path_style
  spaces_access_key_id     = var.spaces_access_key_id
  spaces_secret_access_key = var.spaces_secret_access_key
}

module "cloud_infra_aws" {
  source = "../../02-tf/modules/remote-state/cloud-infra-aws"

  state_bucket             = var.state_bucket
  state_endpoint           = var.state_endpoint
  state_region             = var.state_region
  state_use_path_style     = var.state_use_path_style
  spaces_access_key_id     = var.spaces_access_key_id
  spaces_secret_access_key = var.spaces_secret_access_key
}

locals {
  vault_kv_secret_tags = {
    "env"       = var.env
    "iac"       = "terraform"
    "repo"      = "github.com/rrivirr/rriv-cloud"
    "do_region" = var.do_region
  }
}

module "kv_secrets" {
  source = "../../02-tf/modules/vault/kv-secrets"
  providers = {
    vault = vault
  }

  kv_secret_tags                    = local.vault_kv_secret_tags
  rriv_app_direct_connection_string = module.cloud_infra_do.rriv_app_direct_connection_string
  rriv_app_pool_connection_string   = module.cloud_infra_do.rriv_app_pool_connection_string
  keycloak_db_host                  = module.cloud_infra_do.keycloak_db_host
  keycloak_db_port                  = module.cloud_infra_do.keycloak_db_port
  keycloak_db_name                  = module.cloud_infra_do.keycloak_db_name
  keycloak_db_username              = module.cloud_infra_do.keycloak_db_username
  keycloak_db_password              = module.cloud_infra_do.keycloak_db_password
  keycloak_admin_username           = module.cloud_infra_aws.keycloak_admin_username
  keycloak_admin_password           = module.cloud_infra_aws.keycloak_admin_password
  postgresql_ca_cert                = module.cloud_infra_do.postgresql_ca_cert
  do_dns_api_key                    = var.do_token_rriv_cert_manager
  rriv_api_database_url             = module.cloud_infra_do.rriv_api_database_url
  data_api_database_url             = module.cloud_infra_do.data_api_database_url
}
