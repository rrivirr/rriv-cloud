variable "kv_secret_tags" {
  description = "Tags for KV secrets"
  type        = map(string)
  default     = {}
}

variable "rriv_app_pool_connection_string" {
  description = "Connection string for the ChirpStack application database pool"
  type        = string
}

variable "rriv_app_direct_connection_string" {
  description = "Direct connection string for the ChirpStack application database used for initial migrations"
  type        = string
}

variable "keycloak_db_host" {
  description = "Host for the Keycloak database"
  type        = string
  sensitive   = true
}

variable "keycloak_db_port" {
  description = "Port for the Keycloak database"
  type        = number
}

variable "keycloak_db_name" {
  description = "Name of the Keycloak database"
  type        = string
}

variable "keycloak_db_username" {
  description = "Username for the Keycloak database"
  type        = string
}

variable "keycloak_db_password" {
  description = "Password for the Keycloak database"
  type        = string
  sensitive   = true
}

variable "keycloak_admin_username" {
  description = "Username for the Keycloak admin user"
  type        = string
}

variable "keycloak_admin_password" {
  description = "Password for the Keycloak admin user"
  type        = string
  sensitive   = true
}

variable "postgresql_ca_cert" {
  description = "PostgreSQL CA certificate for SSL connections"
  type        = string
}

variable "do_dns_api_key" {
  description = "DigitalOcean API key for External Secrets Operator to manage DNS records"
  type        = string
  sensitive   = true
}

variable "rriv_api_database_url" {
  description = "Credential string for the RRIV API postgresql database"
  type        = string
}

variable "data_api_database_url" {
  description = "Credential string for the Data API postgresql database"
  type        = string
}
