variable "env" {
  description = "Environment name (dev, staging, prod)"
  type        = string
}

variable "do_token" {
  description = "DigitalOcean API token for this environment"
  type        = string
  sensitive   = true
}

variable "do_region" {
  description = "DigitalOcean region"
  type        = string
  default     = "sfo2"
}

variable "aws_region" {
  description = "AWS region for Keycloak bootstrap creds and GitHub Actions IAM"
  type        = string
  default     = "us-west-1"
}

variable "enable_github_actions" {
  description = "Create the AWS GitHub Actions OIDC role and policy (disabled in prod to match the existing setup)"
  type        = bool
  default     = true
}

variable "rriv_k8s_version" {
  description = "Kubernetes version for the rriv cluster"
  type        = string
  default     = "1.34.12-do.2"
}

variable "rriv_cluster_node_count_min" {
  description = "Minimum number of nodes in the rriv cluster"
  type        = number
}

variable "rriv_cluster_node_count_max" {
  description = "Maximum number of nodes in the rriv cluster"
  type        = number
}

variable "rriv_cluster_node_size" {
  description = "Droplet size for the rriv cluster nodes"
  type        = string
  default     = "s-2vcpu-4gb"
}

variable "rriv_cluster_auto_scale" {
  description = "Whether the rriv cluster node pool autoscales"
  type        = bool
  default     = false
}

variable "state_bucket" {
  description = "Spaces bucket holding the Terraform state"
  type        = string
}

variable "state_endpoint" {
  description = "Spaces S3 endpoint"
  type        = string
  default     = "https://sfo2.digitaloceanspaces.com"
}

variable "state_region" {
  description = "S3 region used by the Spaces backend"
  type        = string
  default     = "us-east-1"
}

variable "state_use_path_style" {
  description = "Use path-style addressing for Spaces"
  type        = bool
  default     = true
}

variable "spaces_access_key_id" {
  description = "Spaces access key for reading Layer 1 state"
  type        = string
  sensitive   = true
}

variable "spaces_secret_access_key" {
  description = "Spaces secret key for reading Layer 1 state"
  type        = string
  sensitive   = true
}
