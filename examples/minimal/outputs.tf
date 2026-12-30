output "account_names" {
  description = "The names of the accounts."
  value       = keys(module.account.ids)
}
