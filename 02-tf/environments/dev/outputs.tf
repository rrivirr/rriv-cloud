output "DEV_GITHUB_ACTIONS_AWS_ROLE_ARN" {
  value       = "${module.cloud_infra_aws.github_actions_role_arn} # goes in Github org settings variables"
  description = "ARN of the GitHub Actions IAM role"
}

output "vault_k8s_cluster_kubeconfig" {
  value       = module.security_infra.vault_cluster_kubeconfig
  sensitive   = true
  description = "Kubeconfig for the Vault Kubernetes cluster"
}

output "KUBECONFIG" {
  value       = "${module.security_infra.vault_cluster_kubeconfig_path}:${module.cloud_infra_do.rriv_cluster_kubeconfig_path} # goes in .zshrc or .bashrc"
  description = "$KUBECONFIG environment variable for accessing both Vault and rriv Kubernetes clusters"
}

output "rriv_app_pool_connection_string" {
  value       = module.cloud_infra_do.rriv_app_pool_connection_string
  sensitive   = true
  description = "Connection string for the ChirpStack application database pool"
}

output "rriv_app_direct_connection_string" {
  value       = module.cloud_infra_do.rriv_app_direct_connection_string
  sensitive   = true
  description = "Direct connection string for the ChirpStack application database"
}

output "PROTONPASS_vault_kat_password" {
  value       = module.vault_identities.kat_password
  sensitive   = true
  description = "Password for the kat user in Vault"
}

output "PROTONPASS_vault_zaven_password" {
  value       = module.vault_identities.zaven_password
  sensitive   = true
  description = "Password for the zaven user in Vault"
}

output "PROTONPASS_vault_daniel_password" {
  value       = module.vault_identities.daniel_password
  sensitive   = true
  description = "Password for the daniel user in Vault"
}

output "vault_auth_ca_cert" {
  value       = module.vault_kubernetes_auth.vault_auth_ca_cert
  sensitive   = true
  description = "Vault authentication CA certificate"
}

output "postgresql_ca_cert" {
  value       = module.cloud_infra_do.postgresql_ca_cert
  sensitive   = true
  description = "PostgreSQL CA certificate for SSL connections"
}

output "headscale_oidc_client_id" {
  value       = module.keycloak_config.headscale_oidc_client_id
  description = "Client ID for the Headscale service"
}

# Enter this manually into Vault since Keycloak has to be applied first
output "headscale_oidc_client_secret" {
  value       = module.keycloak_config.headscale_oidc_client_secret
  sensitive   = true
  description = "Client secret for the Headscale service"
}

output "do_api_key_secret_arn" {
  value = module.security_infra.do_api_key_secret_arn
  description = "ARN of the Secrets Manager secret containing the DigitalOcean API key for GitHub Actions"
}

output "do_dns_api_token" {
  value       = module.security_infra.do_dns_api_token
  sensitive   = true
  description = "DNS API token for DigitalOcean"
}

output "openfga_store_id" {
  value = module.openfga_config.openfga_store_id
}

output "auth_api_oidc_client_secret" {
  value = module.keycloak_config.auth_api_oidc_client_secret
  sensitive   = true
}

output "rriv_api_oidc_client_secret" {
  value = module.keycloak_config.rriv_api_oidc_client_secret
  sensitive   = true
}

output "data_api_oidc_client_secret" {
  value = module.keycloak_config.data_api_oidc_client_secret
  sensitive   = true
}