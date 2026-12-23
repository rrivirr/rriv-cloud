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
  description = "Spaces access key for reading vault-config state"
  type        = string
  sensitive   = true
}

variable "spaces_secret_access_key" {
  description = "Spaces secret key for reading vault-config state"
  type        = string
  sensitive   = true
}
