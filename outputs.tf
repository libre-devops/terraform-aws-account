output "accounts" {
  description = "Map of account name to the aws_organizations_account resource, without its deprecated status attribute. Sensitive: it holds the email address of every account."
  value       = { for key, account in local.built : key => { for name, value in account : name => value if name != "status" } }
  sensitive   = true
}

output "arns" {
  description = "Map of account name to ARN."
  value       = { for key, account in local.built : key => account.arn }
}

output "ids" {
  description = "Map of account name to the 12 digit account id: the target of a policy or of a permission set, or the account in a role's ARN."
  value       = { for key, account in local.built : key => account.id }
}

output "parent_ids" {
  description = "Map of account name to the id of the root or organizational unit the account is in."
  value       = { for key, account in local.built : key => account.parent_id }
}

output "tags" {
  description = "Map of account name to the tags on the account."
  value       = { for key, account in local.built : key => account.tags }
}
