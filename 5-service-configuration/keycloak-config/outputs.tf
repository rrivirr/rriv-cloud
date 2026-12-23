output "headscale_oidc_client_id" {
  description = "Keycloak client ID for Headscale"
  value       = module.keycloak_config.headscale_oidc_client_id
}

output "headscale_oidc_client_secret" {
  description = "Keycloak client secret for Headscale"
  value       = module.keycloak_config.headscale_oidc_client_secret
  sensitive   = true
}

output "auth_api_oidc_client_secret" {
  description = "Keycloak client secret for auth-api"
  value       = module.keycloak_config.auth_api_oidc_client_secret
  sensitive   = true
}

output "rriv_api_oidc_client_secret" {
  description = "Keycloak client secret for rriv-api"
  value       = module.keycloak_config.rriv_api_oidc_client_secret
  sensitive   = true
}

output "data_api_oidc_client_secret" {
  description = "Keycloak client secret for data-api"
  value       = module.keycloak_config.data_api_oidc_client_secret
  sensitive   = true
}
