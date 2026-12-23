module "security_foundation" {
  source = "../../02-tf/modules/remote-state/security-foundation"

  state_bucket             = var.state_bucket
  state_endpoint           = var.state_endpoint
  state_region             = var.state_region
  state_use_path_style     = var.state_use_path_style
  spaces_access_key_id     = var.spaces_access_key_id
  spaces_secret_access_key = var.spaces_secret_access_key
}

module "keycloak_bootstrap_creds" {
  source = "../../02-tf/modules/aws/keycloak-bootstrap-creds"
  providers = {
    aws = aws
  }

  env = var.env
}

module "github_actions" {
  count  = var.enable_github_actions ? 1 : 0
  source = "../../02-tf/modules/aws/github-actions"
  providers = {
    aws = aws
  }

  env                                  = var.env
  secret_github_actions_do_api_key_arn = module.security_foundation.do_api_key_secret_arn
}
