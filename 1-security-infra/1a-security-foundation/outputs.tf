output "vpc_id" {
  value       = module.vpc.vpc_id
  description = "Shared VPC ID for the environment"
}

output "vault_iam_user_name" {
  value = module.vault_iam.vault_iam_user_name
}

output "do_api_key_secret_arn" {
  value       = module.do_api_key.secret_github_actions_do_api_key_arn
  description = "ARN of the Secrets Manager secret containing the DigitalOcean API key for GitHub Actions"
}

output "vault_cluster_id" {
  value = module.vault_cluster.cluster_id
}

output "vault_cluster_hostname" {
  value = module.vault_cluster.cluster_hostname
}

output "vault_cluster_kubeconfig" {
  value       = module.vault_cluster.cluster_kubeconfig
  sensitive   = true
  description = "Kubeconfig for the Vault Kubernetes cluster"
}

output "vault_cluster_kubeconfig_path" {
  value = module.vault_cluster.cluster_kubeconfig_path
}

output "vault_cluster_token" {
  value     = module.vault_cluster.cluster_token
  sensitive = true
}

output "vault_cluster_ca_certificate" {
  value = module.vault_cluster.cluster_ca_certificate
}

output "vault_iam_user_access_key_secret_name" {
  value = var.vault_iam_user_access_key_secret_name
}

output "vault_kms_key_alias" {
  value = var.vault_kms_key_alias
}
