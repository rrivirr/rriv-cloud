module "security_infra" {
  source = "../02-tf/modules/remote-state/security-infra"

  state_bucket             = var.state_bucket
  state_endpoint           = var.state_endpoint
  state_region             = var.state_region
  state_use_path_style     = var.state_use_path_style
  spaces_access_key_id     = var.spaces_access_key_id
  spaces_secret_access_key = var.spaces_secret_access_key
}

module "keycloak_bootstrap_creds" {
  source = "../02-tf/modules/aws/keycloak-bootstrap-creds"
  providers = {
    aws = aws
  }

  env = var.env
}

module "postgresdb" {
  source = "../02-tf/modules/do/postgresdb"
  providers = {
    digitalocean = digitalocean
  }

  env    = var.env
  vpc_id = module.security_infra.vpc_id
}

module "github_actions" {
  count  = var.enable_github_actions ? 1 : 0
  source = "../02-tf/modules/aws/github-actions"
  providers = {
    aws = aws
  }

  env                                  = var.env
  secret_github_actions_do_api_key_arn = module.security_infra.do_api_key_secret_arn
}

module "rriv_cluster" {
  source = "../02-tf/modules/do/k8s-cluster"
  providers = {
    digitalocean = digitalocean
  }

  env            = var.env
  service        = "rriv"
  do_region      = var.do_region
  node_count_min = var.rriv_cluster_node_count_min
  node_count_max = var.rriv_cluster_node_count_max
  auto_scale     = var.rriv_cluster_auto_scale
  node_size      = var.rriv_cluster_node_size
  k8s_version    = var.rriv_k8s_version
  vpc_id         = module.security_infra.vpc_id
}
