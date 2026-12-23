output "kat_password" {
  value     = module.identities.kat_password
  sensitive = true
}

output "zaven_password" {
  value     = module.identities.zaven_password
  sensitive = true
}

output "daniel_password" {
  value     = module.identities.daniel_password
  sensitive = true
}
