output "keycloak_smtp_creds" {
  value     = module.kv_secrets.keycloak_smtp_creds
  sensitive = true
}
