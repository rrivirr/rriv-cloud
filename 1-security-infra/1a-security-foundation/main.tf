module "vpc" {
  source = "../../02-tf/modules/do/vpc"
  providers = {
    digitalocean = digitalocean
  }

  env       = var.env
  region    = var.do_region
  vpc_octet = var.vpc_octet
}

module "vault_iam" {
  source = "../../02-tf/modules/aws/vault-iam-user"
  providers = {
    aws = aws
  }

  env                             = var.env
  iam_user_access_key_secret_name = var.vault_iam_user_access_key_secret_name
  kms_key_alias                   = var.vault_kms_key_alias
}

module "do_api_key" {
  source = "../../02-tf/modules/aws/do-api-key"
  providers = {
    aws = aws
  }

  env                       = var.env
  do_dns_api_key            = var.do_token
  do_github_actions_api_key = var.do_github_actions_api_key
  vault_iam_user_name       = module.vault_iam.vault_iam_user_name

  depends_on = [
    module.vault_iam,
  ]
}

module "vault_cluster" {
  source = "../../02-tf/modules/do/k8s-cluster"
  providers = {
    digitalocean = digitalocean
  }

  env            = var.env
  service        = "vault"
  do_region      = var.do_region
  node_count_min = var.vault_cluster_node_count_min
  node_count_max = var.vault_cluster_node_count_max
  auto_scale     = var.vault_cluster_auto_scale
  node_size      = var.vault_cluster_node_size
  k8s_version    = var.vault_k8s_version
  vpc_id         = module.vpc.vpc_id

  depends_on = [
    module.vpc,
    module.do_api_key,
  ]
}
