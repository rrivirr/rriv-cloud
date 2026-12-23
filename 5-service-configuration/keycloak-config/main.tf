module "vault_config" {
  source = "../../02-tf/modules/remote-state/vault-config"

  state_bucket             = var.state_bucket
  state_endpoint           = var.state_endpoint
  state_region             = var.state_region
  state_use_path_style     = var.state_use_path_style
  spaces_access_key_id     = var.spaces_access_key_id
  spaces_secret_access_key = var.spaces_secret_access_key
}

module "keycloak_config" {
  source = "../../02-tf/modules/keycloak"
  providers = {
    keycloak = keycloak
  }

  env           = var.env
  smtp_username = module.vault_config.keycloak_smtp_creds["username"]
  smtp_password = module.vault_config.keycloak_smtp_creds["password"]
}
