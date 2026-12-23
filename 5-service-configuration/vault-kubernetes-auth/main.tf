module "cloud_infra" {
  source = "../../02-tf/modules/remote-state/cloud-infra-do"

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

module "kubernetes_auth" {
  source = "../../02-tf/modules/vault/kubernetes-auth"
  providers = {
    vault = vault
  }

  rriv_kubernetes_host    = module.cloud_infra.rriv_cluster_hostname
  rriv_token_reviewer_jwt = module.rriv_cluster_secrets.vault_auth_token_data
  rriv_kubernetes_ca_cert = module.rriv_cluster_secrets.vault_auth_ca_cert
}
