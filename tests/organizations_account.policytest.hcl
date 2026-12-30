policytest {
  targets = ["organizations_account.policy.hcl"]
}

# What the module builds when only the required inputs are given.
resource "aws_organizations_account" "module_defaults" {
  attrs = {
    close_on_deletion = false
  }
}

# The provider uses false when close_on_deletion is left out.
resource "aws_organizations_account" "close_on_deletion_left_out" {
  attrs = {
    close_on_deletion = null
  }
}

resource "aws_organizations_account" "closed_on_deletion" {
  expect_failure = true
  attrs = {
    close_on_deletion = true
  }
}
