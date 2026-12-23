output "vault_auth_ca_cert" {
  value     = module.rriv_cluster_secrets.vault_auth_ca_cert
  sensitive = true
}
