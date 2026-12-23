output "keycloak_smtp_creds" {
  value     = jsondecode(resource.vault_kv_secret_v2.keycloak_smtp_creds.data_json)
  sensitive = true
}
