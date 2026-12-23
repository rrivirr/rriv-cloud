module "policies" {
  source = "../../02-tf/modules/vault/policies"
  providers = {
    vault = vault
  }
}
