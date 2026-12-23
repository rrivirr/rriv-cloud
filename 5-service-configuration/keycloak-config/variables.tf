variable "env" {
  description = "Environment name (dev, staging, prod)"
  type        = string
}

variable "keycloak_client_secret" {
  description = "Keycloak client secret for the Terraform client (created manually in Keycloak)"
  type        = string
  sensitive   = true
  default     = ""
}

variable "keycloak_smtp_username" {
  description = "SMTP username for the Keycloak realm email configuration"
  type        = string
}

variable "keycloak_smtp_password" {
  description = "SMTP password for the Keycloak realm email configuration"
  type        = string
  sensitive   = true
}
