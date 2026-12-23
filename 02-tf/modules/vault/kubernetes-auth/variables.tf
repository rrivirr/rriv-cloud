variable "rriv_kubernetes_host" {
  description = "Kubernetes API server URL for the RRIV cluster"
  type        = string
}

variable "rriv_token_reviewer_jwt" {
  description = "JWT token for the RRIV Kubernetes service account to review tokens"
  type        = string
  sensitive   = true
}

variable "rriv_kubernetes_ca_cert" {
  description = "CA certificate for the RRIV Kubernetes API server"
  type        = string
  sensitive   = true
}

variable "keycloak_auth_service_account_name" {
  description = "Service account name for Keycloak authentication"
  type        = string
  default     = "keycloak-sa"
}

variable "headscale_auth_service_account_name" {
  description = "Service account name for Headscale authentication"
  type        = string
  default     = "headscale-sa"
}
