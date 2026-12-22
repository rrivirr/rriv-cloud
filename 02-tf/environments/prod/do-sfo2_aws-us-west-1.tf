### Layer 1 security infra outputs (1-security-infra). Apply Layer 1 before this root.
### Layer 3 cloud infra outputs (3-cloud-infra). Apply Layer 3 before this root.
### The remaining modules here are Layers 4-5 until they are split out.

module "cloud_infra" {
  source = "../../modules/remote-state/cloud-infra"

  state_bucket             = var.state_bucket
  state_endpoint           = var.state_endpoint
  state_region             = var.state_region
  state_use_path_style     = var.state_use_path_style
  spaces_access_key_id     = var.spaces_access_key_id
  spaces_secret_access_key = var.spaces_secret_access_key
}

module "security_infra" {
  source = "../../modules/remote-state/security-infra"

  state_bucket             = var.state_bucket
  state_endpoint           = var.state_endpoint
  state_region             = var.state_region
  state_use_path_style     = var.state_use_path_style
  spaces_access_key_id     = var.spaces_access_key_id
  spaces_secret_access_key = var.spaces_secret_access_key
}

### Remaining Layers 4-5 modules (until split out).

#####################################################
# ## THIS IS THE POINT AT WHICH HELM MUST BE APPLIED ##
# #####################################################

# # k8s secrets for the rriv app
# # Most secrets are created by Vault, but there are a couple needed to 
# # authenticate rriv with vault
module "prod_k8s_sfo2_rriv_cluster_secrets" {
  source = "../../modules/k8s/rriv-cluster-secrets"
  providers = {
    kubernetes = kubernetes.prod-sfo2-k8s-rriv
  }
}

# # Vault provider configuration module
module "prod_vault_sfo2" {
  source = "../../modules/vault"
  providers = {
    vault = vault.prod-sfo2-vault
  }

  env                  = local.env
  kv_secret_tags       = local.vault_kv_secret_tags
  rriv_token_reviewer_jwt    = module.prod_k8s_sfo2_rriv_cluster_secrets.vault_auth_token_data
  rriv_kubernetes_ca_cert    = module.prod_k8s_sfo2_rriv_cluster_secrets.vault_auth_ca_cert
  rriv_app_direct_connection_string = module.cloud_infra.rriv_app_direct_connection_string
  rriv_app_pool_connection_string = module.cloud_infra.rriv_app_pool_connection_string
  keycloak_db_host          = module.cloud_infra.keycloak_db_host
  keycloak_db_port          = module.cloud_infra.keycloak_db_port
  keycloak_db_name          = module.cloud_infra.keycloak_db_name
  keycloak_db_username      = module.cloud_infra.keycloak_db_username
  keycloak_db_password      = module.cloud_infra.keycloak_db_password
  keycloak_admin_username    = module.cloud_infra.keycloak_admin_username
  keycloak_admin_password    = module.cloud_infra.keycloak_admin_password
  postgresql_ca_cert         = module.cloud_infra.postgresql_ca_cert
  rriv_kubernetes_host       = module.cloud_infra.rriv_cluster_hostname
  do_dns_api_key             = var.do_token_rriv_cert_manager
  do_registry_auth_token     = var.do_registry_auth_token
  data_api_database_url       = module.cloud_infra.data_api_database_url
  rriv_api_database_url       = module.cloud_infra.rriv_api_database_url
  firmware_signing            = true

  depends_on = [
    module.prod_k8s_sfo2_rriv_cluster_secrets,
  ]
}

module "prod_keycloak_sfo2" {
  source = "../../modules/keycloak"
  providers = {
    keycloak = keycloak.prod-sfo2-keycloak
  }

  env = local.env
  smtp_username = module.prod_vault_sfo2.keycloak_smtp_creds["username"]
  smtp_password = module.prod_vault_sfo2.keycloak_smtp_creds["password"]

  depends_on = [
    module.prod_vault_sfo2,
  ]
}

module "prod_openfga" {
  source = "../../modules/openfga"
}