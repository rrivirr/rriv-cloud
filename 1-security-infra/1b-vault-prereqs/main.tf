resource "kubernetes_namespace_v1" "vault" {
  metadata {
    name = "vault"
  }
}

resource "kubernetes_namespace_v1" "cert_manager" {
  metadata {
    name = "cert-manager"
  }
}

module "vault_cluster_secrets" {
  source = "../../02-tf/modules/k8s/vault-cluster-secrets"
  providers = {
    kubernetes = kubernetes
    aws        = aws
  }

  env                                   = var.env
  do_token                              = var.do_token
  do_token_rriv_cert_manager            = var.do_token_rriv_cert_manager
  vault_iam_user_access_key_secret_name = var.vault_iam_user_access_key_secret_name
  vault_kms_key_alias                   = var.vault_kms_key_alias

  depends_on = [
    kubernetes_namespace_v1.vault,
    kubernetes_namespace_v1.cert_manager,
  ]
}
