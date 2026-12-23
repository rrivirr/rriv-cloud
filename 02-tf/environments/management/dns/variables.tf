variable "do_token" {
  type        = string
  description = "DigitalOcean API token for the management account"
}

variable "dev_do_token" {
  type        = string
  description = "DigitalOcean read API token for the dev environment (load balancer IP lookup)"
}

variable "staging_do_token" {
  type        = string
  description = "DigitalOcean read API token for the staging environment (load balancer IP lookup)"
}

variable "prod_do_token" {
  type        = string
  description = "DigitalOcean read API token for the prod environment (load balancer IP lookup)"
}
