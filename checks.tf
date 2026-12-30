# check blocks run after every plan and apply and emit a warning (without blocking) when an
# invariant is violated. They are the place to enforce module-wide consistency.

# The module does nothing without at least one account.
check "has_accounts" {
  assert {
    condition     = length(var.accounts) > 0
    error_message = "No accounts were supplied, so this module creates nothing."
  }
}

# Closing an account ends everything inside it, so this is the default that matters most.
check "accounts_are_protected" {
  assert {
    condition     = alltrue([for a in values(var.accounts) : a.prevent_destroy])
    error_message = "An account has prevent_destroy = false, so a plan can close it, remove it from the organisation or replace it. Fine for an account with nothing in it that matters."
  }
}

# This only has an effect when the account is not protected.
check "accounts_are_not_closed_on_deletion" {
  assert {
    condition     = alltrue([for a in values(var.accounts) : !a.close_on_deletion])
    error_message = "An account has close_on_deletion = true, so taking it out of accounts closes it. A closed account can be reopened for 90 days and then it is gone, and its email address cannot be used again."
  }
}
