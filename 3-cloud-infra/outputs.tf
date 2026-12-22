output "keycloak_admin_username" {
  value = module.keycloak_bootstrap_creds.admin_username
}

output "keycloak_admin_password" {
  value     = module.keycloak_bootstrap_creds.admin_password
  sensitive = true
}

output "rriv_app_pool_connection_string" {
  value       = module.postgresdb.rriv_app_pool_connection_string
  sensitive   = true
  description = "Connection string for the ChirpStack application database pool"
}

output "rriv_app_direct_connection_string" {
  value       = module.postgresdb.rriv_app_direct_connection_string
  sensitive   = true
  description = "Direct connection string for the ChirpStack application database"
}

output "keycloak_db_username" {
  value = module.postgresdb.keycloak_db_username
}

output "keycloak_db_password" {
  value     = module.postgresdb.keycloak_db_password
  sensitive = true
}

output "keycloak_db_host" {
  value     = module.postgresdb.keycloak_db_host
  sensitive = true
}

output "keycloak_db_port" {
  value = module.postgresdb.keycloak_db_port
}

output "keycloak_db_name" {
  value = module.postgresdb.keycloak_db_name
}

output "postgresql_ca_cert" {
  value     = module.postgresdb.postgresql_ca_cert
  sensitive = true
}

output "rriv_api_database_url" {
  value     = module.postgresdb.rriv_api_database_url
  sensitive = true
}

output "data_api_database_url" {
  value     = module.postgresdb.data_api_database_url
  sensitive = true
}

output "github_actions_role_arn" {
  value       = one(module.github_actions[*].github_actions_role_arn)
  description = "ARN of the GitHub Actions IAM role (null when enable_github_actions is false)"
}

output "rriv_cluster_kubeconfig" {
  value       = module.rriv_cluster.cluster_kubeconfig
  sensitive   = true
  description = "Kubeconfig for the rriv Kubernetes cluster"
}

output "rriv_cluster_kubeconfig_path" {
  value = module.rriv_cluster.cluster_kubeconfig_path
}

output "rriv_cluster_hostname" {
  value = module.rriv_cluster.cluster_hostname
}

output "rriv_cluster_id" {
  value = module.rriv_cluster.cluster_id
}

output "rriv_cluster_token" {
  value     = module.rriv_cluster.cluster_token
  sensitive = true
}

output "rriv_cluster_ca_certificate" {
  value     = module.rriv_cluster.cluster_ca_certificate
  sensitive = true
}
