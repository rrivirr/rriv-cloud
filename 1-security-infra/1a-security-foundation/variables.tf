variable "env" {
  description = "Environment name (dev, staging, prod)"
  type        = string
}

variable "do_token" {
  description = "DigitalOcean API token for this environment"
  type        = string
  sensitive   = true
}

variable "do_github_actions_api_key" {
  description = "DigitalOcean API key for GitHub Actions"
  type        = string
  sensitive   = true
  default     = ""
}

variable "do_region" {
  description = "DigitalOcean region"
  type        = string
  default     = "sfo2"
}

variable "aws_region" {
  description = "AWS region for Vault IAM/KMS resources"
  type        = string
  default     = "us-west-1"
}

variable "vpc_octet" {
  description = "Second octet for the VPC range (10.X.0.0/16)"
  type        = number
  default     = 10
}

variable "vault_iam_user_access_key_secret_name" {
  description = "AWS Secrets Manager secret holding the Vault IAM user access keys"
  type        = string
}

variable "vault_kms_key_alias" {
  description = "Alias of the KMS key used to auto-unseal Vault"
  type        = string
}

variable "vault_k8s_version" {
  description = "Kubernetes version for the Vault cluster"
  type        = string
  default     = "1.34.12-do.2"
}

variable "vault_cluster_node_count_min" {
  description = "Minimum number of nodes in the Vault cluster"
  type        = number
}

variable "vault_cluster_node_count_max" {
  description = "Maximum number of nodes in the Vault cluster"
  type        = number
}

variable "vault_cluster_node_size" {
  description = "Droplet size for the Vault cluster nodes"
  type        = string
  default     = "s-1vcpu-2gb"
}

variable "vault_cluster_auto_scale" {
  description = "Whether the Vault cluster node pool autoscales"
  type        = bool
  default     = false
}
