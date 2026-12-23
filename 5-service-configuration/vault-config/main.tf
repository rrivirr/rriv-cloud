module "cloud_infra" {
  source = "../../02-tf/modules/remote-state/cloud-infra"

  state_bucket             = var.state_bucket
  state_endpoint           = var.state_endpoint
  state_region             = var.state_region
  state_use_path_style     = var.state_use_path_style
  spaces_access_key_id     = var.spaces_access_key_id
  spaces_secret_access_key = var.spaces_secret_access_key
}

# Reads the vault-auth-token created by Layer 4 (rriv-external-vault-connect)
# from the rriv cluster.
module "rriv_cluster_secrets" {
  source = "../../02-tf/modules/k8s/rriv-cluster-secrets"
  providers = {
    kubernetes = kubernetes
  }
}

locals {
  vault_kv_secret_tags = {
    "env"       = var.env
    "iac"       = "terraform"
    "repo"      = "github.com/rrivirr/rriv-cloud"
    "do_region" = var.do_region
  }
}

module "vault_config" {
  source = "../../02-tf/modules/vault"
  providers = {
    vault = vault
  }

  env                       = var.env
  kv_secret_tags            = local.vault_kv_secret_tags
  rriv_token_reviewer_jwt   = module.rriv_cluster_secrets.vault_auth_token_data
  rriv_kubernetes_ca_cert   = module.rriv_cluster_secrets.vault_auth_ca_cert
  rriv_app_direct_connection_string = module.cloud_infra.rriv_app_direct_connection_string
  rriv_app_pool_connection_string   = module.cloud_infra.rriv_app_pool_connection_string
  keycloak_db_host          = module.cloud_infra.keycloak_db_host
  keycloak_db_port          = module.cloud_infra.keycloak_db_port
  keycloak_db_name          = module.cloud_infra.keycloak_db_name
  keycloak_db_username      = module.cloud_infra.keycloak_db_username
  keycloak_db_password      = module.cloud_infra.keycloak_db_password
  keycloak_admin_username   = module.cloud_infra.keycloak_admin_username
  keycloak_admin_password   = module.cloud_infra.keycloak_admin_password
  postgresql_ca_cert        = module.cloud_infra.postgresql_ca_cert
  rriv_kubernetes_host      = module.cloud_infra.rriv_cluster_hostname
  do_dns_api_key            = var.do_token_rriv_cert_manager
  do_registry_auth_token    = var.do_registry_auth_token
  data_api_database_url     = module.cloud_infra.data_api_database_url
  rriv_api_database_url     = module.cloud_infra.rriv_api_database_url
  firmware_signing          = var.firmware_signing
}
