module "management_do_sfo2_vpc" {
  source = "../../../modules/do/vpc"
  providers = {
    digitalocean = digitalocean.management-sfo2
  }

  env       = local.env
  region    = local.do_region
  vpc_octet = local.vpc_octet
}

module "do_sfo2_headscale" {
  source = "../../../modules/do/headscale"
  providers = {
    digitalocean = digitalocean.management-sfo2
  }

  do_token           = var.do_token
  ssh_key_public     = var.ssh_key_public
  admin_ip           = var.ssh_admin_ip
  oidc_issuer        = var.headscale_oidc_issuer
  oidc_client_id     = var.headscale_oidc_client_id
  oidc_client_secret = var.headscale_oidc_client_secret
  gated_services     = local.headscale_gated_services

  depends_on = [
    module.management_do_sfo2_vpc,
  ]
}
