module "identities" {
  source = "../../02-tf/modules/vault/identities"
  providers = {
    vault = vault
  }
}
