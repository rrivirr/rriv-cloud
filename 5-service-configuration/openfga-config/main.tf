module "openfga_config" {
  source = "../../02-tf/modules/openfga"
  providers = {
    openfga = openfga
  }
}
