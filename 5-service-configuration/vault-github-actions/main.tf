module "github_actions" {
  source = "../../02-tf/modules/vault/github-actions"
  providers = {
    vault = vault
  }

  firmware_signing              = var.firmware_signing
  firmware_repo                 = var.firmware_repo
  github_actions_vault_audience = var.github_actions_vault_audience
}
