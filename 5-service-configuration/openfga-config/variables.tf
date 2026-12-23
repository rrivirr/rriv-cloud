variable "openfga_api_url" {
  description = "OpenFGA HTTP API URL, usually a localhost port-forward to the rriv cluster"
  type        = string
  default     = "http://localhost:8080"
}
