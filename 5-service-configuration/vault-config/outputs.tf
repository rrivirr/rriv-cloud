output "keycloak_smtp_creds" {
  value     = module.vault_config.keycloak_smtp_creds
  sensitive = true
}

output "kat_password" {
  value     = module.vault_config.kat_password
  sensitive = true
}

output "zaven_password" {
  value     = module.vault_config.zaven_password
  sensitive = true
}

output "daniel_password" {
  value     = module.vault_config.daniel_password
  sensitive = true
}

output "vault_auth_ca_cert" {
  value     = module.rriv_cluster_secrets.vault_auth_ca_cert
  sensitive = true
}
