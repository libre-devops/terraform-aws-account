output "account_names" {
  description = "The names of the accounts."
  value       = keys(module.account.ids)
}

output "organizational_unit_ids" {
  description = "Map of organizational unit path to id."
  value       = module.ou.ids
}
