output "do_dns_api_token" {
  value       = module.vault_cluster_secrets.do_dns_api_token
  sensitive   = true
  description = "DNS API token stored for the Vault cluster cert-manager"
}
