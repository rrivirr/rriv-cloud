module "keycloak_config" {
  source = "../../02-tf/modules/keycloak"
  providers = {
    keycloak = keycloak
  }

  env           = var.env
  smtp_username = var.keycloak_smtp_username
  smtp_password = var.keycloak_smtp_password
}
