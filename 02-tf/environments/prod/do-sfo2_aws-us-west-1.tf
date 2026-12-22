### Layer 1 security infra outputs. Apply 1-security-infra before this root.
### The remaining modules here are Layers 3-5 until they are split out.

module "security_infra" {
  source = "../../modules/remote-state/security-infra"

  state_bucket             = var.state_bucket
  state_endpoint           = var.state_endpoint
  state_region             = var.state_region
  state_use_path_style     = var.state_use_path_style
  spaces_access_key_id     = var.spaces_access_key_id
  spaces_secret_access_key = var.spaces_secret_access_key
}

module "prod_aws_us-west-1_keycloak_bootstrap_creds" {
  source = "../../modules/aws/keycloak-bootstrap-creds"
  providers = {
    aws = aws.prod-us-west-1
  }

  env = local.env
}

module "prod_do_sfo2_postgresdb" {
  source = "../../modules/do/postgresdb"
  providers = {
    digitalocean = digitalocean
  }

  env            = local.env
  vpc_id         = module.security_infra.vpc_id
}

# # ### Modules that depend each other are below

# module "prod_aws_us-west-1_github_actions" {
#   source = "../../modules/aws/github-actions"
#   providers = {
#     aws = aws.prod-us-west-1
#   }

#   env = local.env
#   secret_github_actions_do_api_key_arn = module.security_infra.do_api_key_secret_arn

#   depends_on = [
#     module.prod_aws_us-west-1_do_api_key
#   ]
# }

# # # rriv app k8s cluster
module "prod_do_sfo2_k8s_rriv_cluster" {
  source = "../../modules/do/k8s-cluster"
  providers = {
    digitalocean = digitalocean
  }

  env          = local.env
  service      = "rriv"
  do_region    = local.do_region
  node_count_min   = local.rriv_cluster_node_count_min
  node_count_max   = local.rriv_cluster_node_count_max
  node_size    = local.rriv_cluster_node_size
  auto_scale                 = local.rriv_cluster_auto_scale
  vpc_id       = module.security_infra.vpc_id
  k8s_version                = "1.34.1-do.0"
}

# #####################################################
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

  depends_on = [
    module.prod_do_sfo2_k8s_rriv_cluster,
  ]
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
  rriv_app_direct_connection_string = module.prod_do_sfo2_postgresdb.rriv_app_direct_connection_string
  rriv_app_pool_connection_string = module.prod_do_sfo2_postgresdb.rriv_app_pool_connection_string
  keycloak_db_host          = module.prod_do_sfo2_postgresdb.keycloak_db_host
  keycloak_db_port          = module.prod_do_sfo2_postgresdb.keycloak_db_port
  keycloak_db_name          = module.prod_do_sfo2_postgresdb.keycloak_db_name
  keycloak_db_username      = module.prod_do_sfo2_postgresdb.keycloak_db_username
  keycloak_db_password      = module.prod_do_sfo2_postgresdb.keycloak_db_password
  keycloak_admin_username    = module.prod_aws_us-west-1_keycloak_bootstrap_creds.admin_username
  keycloak_admin_password    = module.prod_aws_us-west-1_keycloak_bootstrap_creds.admin_password
  postgresql_ca_cert         = module.prod_do_sfo2_postgresdb.postgresql_ca_cert
  rriv_kubernetes_host       = module.prod_do_sfo2_k8s_rriv_cluster.cluster_hostname
  do_dns_api_key             = var.do_token_rriv_cert_manager
  do_registry_auth_token     = var.do_registry_auth_token
  data_api_database_url       = module.prod_do_sfo2_postgresdb.data_api_database_url
  rriv_api_database_url       = module.prod_do_sfo2_postgresdb.rriv_api_database_url
  firmware_signing            = true

  depends_on = [
    module.prod_k8s_sfo2_rriv_cluster_secrets,
    module.prod_do_sfo2_postgresdb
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
    module.prod_aws_us-west-1_keycloak_bootstrap_creds,
  ]
}

module "prod_openfga" {
  source = "../../modules/openfga"
}