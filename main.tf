# Member accounts of an AWS Organizations organisation. An account holds everything inside it, so by
# default Terraform refuses to close one, remove it from the organisation or replace it.

locals {
  built = merge(aws_organizations_account.this, aws_organizations_account.unprotected)
}

# Terraform takes only a literal for prevent_destroy, so there are two blocks with the same arguments:
# this one, and unprotected for the accounts with prevent_destroy = false.
resource "aws_organizations_account" "this" {
  for_each = { for key, account in var.accounts : key => account if account.prevent_destroy }

  name      = each.value.name == null ? each.key : each.value.name
  email     = each.value.email
  parent_id = each.value.parent_id
  tags      = merge(var.tags, each.value.tags)

  role_name                  = each.value.role_name
  iam_user_access_to_billing = each.value.iam_user_access_to_billing
  create_govcloud            = each.value.create_govcloud
  close_on_deletion          = each.value.close_on_deletion

  timeouts {
    create = each.value.timeouts.create
    update = each.value.timeouts.update
    delete = each.value.timeouts.delete
  }

  lifecycle {
    prevent_destroy = true

    # AWS takes these three when it makes the account and never reports them again. Without this, an
    # imported account would be replaced over role_name and iam_user_access_to_billing.
    ignore_changes = [create_govcloud, iam_user_access_to_billing, role_name]
  }
}

resource "aws_organizations_account" "unprotected" {
  for_each = { for key, account in var.accounts : key => account if !account.prevent_destroy }

  name      = each.value.name == null ? each.key : each.value.name
  email     = each.value.email
  parent_id = each.value.parent_id
  tags      = merge(var.tags, each.value.tags)

  role_name                  = each.value.role_name
  iam_user_access_to_billing = each.value.iam_user_access_to_billing
  create_govcloud            = each.value.create_govcloud
  close_on_deletion          = each.value.close_on_deletion

  timeouts {
    create = each.value.timeouts.create
    update = each.value.timeouts.update
    delete = each.value.timeouts.delete
  }

  lifecycle {
    # The same three as above.
    ignore_changes = [create_govcloud, iam_user_access_to_billing, role_name]
  }
}
