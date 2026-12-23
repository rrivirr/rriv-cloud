output "keycloak_admin_username" {
  value = module.keycloak_bootstrap_creds.admin_username
}

output "keycloak_admin_password" {
  value     = module.keycloak_bootstrap_creds.admin_password
  sensitive = true
}

output "github_actions_role_arn" {
  value       = one(module.github_actions[*].github_actions_role_arn)
  description = "ARN of the GitHub Actions IAM role (null when enable_github_actions is false)"
}
