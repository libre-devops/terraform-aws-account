# Plan-time tests for the module. The aws provider is mocked, so no credentials and no cloud calls
# are needed:
#   terraform init -backend=false && terraform test

mock_provider "aws" {
  mock_resource "aws_organizations_account" {
    defaults = {
      id  = "444455556666"
      arn = "arn:aws:organizations::111122223333:account/o-ab12cd34ef/444455556666"
    }
  }
}

variables {
  accounts = {
    "libre-devops-uat" = { email = "aws+libre-devops-uat@example.com" }
  }
}

# What the module builds when only the required inputs are given.
run "defaults" {
  command = plan

  assert {
    condition     = toset(keys(aws_organizations_account.this)) == toset(["libre-devops-uat"]) && length(aws_organizations_account.unprotected) == 0
    error_message = "An account should be in the block with prevent_destroy unless it is taken out."
  }

  assert {
    condition     = aws_organizations_account.this["libre-devops-uat"].name == "libre-devops-uat" && aws_organizations_account.this["libre-devops-uat"].email == "aws+libre-devops-uat@example.com"
    error_message = "The account's name should be its key, with the email given."
  }

  assert {
    condition     = aws_organizations_account.this["libre-devops-uat"].role_name == "OrganizationAccountAccessRole"
    error_message = "The role for the management account should have the name AWS gives it."
  }

  assert {
    condition     = aws_organizations_account.this["libre-devops-uat"].iam_user_access_to_billing == "ALLOW"
    error_message = "IAM users and roles with the permissions should be able to read the bill."
  }

  assert {
    condition     = aws_organizations_account.this["libre-devops-uat"].close_on_deletion == false && aws_organizations_account.this["libre-devops-uat"].create_govcloud == false
    error_message = "An account should not be closed on deletion, and should have no GovCloud account."
  }
}

# A test cannot expect the error of prevent_destroy, so this reads the two blocks as text. Losing the
# line would change no plan here and leave every account unprotected.
run "only_the_first_block_has_prevent_destroy" {
  command = plan

  assert {
    condition     = can(regex("\\n\\s+prevent_destroy = true\\n", regex("(?s)resource \"aws_organizations_account\" \"this\" \\{.*?\\n\\}", file("${path.module}/main.tf"))))
    error_message = "aws_organizations_account.this must have prevent_destroy = true."
  }

  assert {
    condition     = !can(regex("prevent_destroy = ", regex("(?s)resource \"aws_organizations_account\" \"unprotected\" \\{.*?\\n\\}", file("${path.module}/main.tf"))))
    error_message = "aws_organizations_account.unprotected must not have prevent_destroy: it is the way out."
  }
}

run "every_input_passes_through" {
  command = plan

  variables {
    tags = { Environment = "Tst", Owner = "platform" }
    accounts = {
      "libre-devops-prod" = {
        email                      = "aws+libre-devops-prod@example.com"
        name                       = "Libre DevOps production"
        parent_id                  = "ou-ab12-11111111"
        role_name                  = "ManagementAccess"
        iam_user_access_to_billing = "DENY"
        create_govcloud            = true
        tags                       = { Owner = "workloads", Purpose = "Production" }
        timeouts                   = { create = "20m", update = "15m", delete = "30m" }
      }
    }
  }

  assert {
    condition     = aws_organizations_account.this["libre-devops-prod"].name == "Libre DevOps production" && aws_organizations_account.this["libre-devops-prod"].parent_id == "ou-ab12-11111111"
    error_message = "name should win over the key, and parent_id should pass through."
  }

  assert {
    condition     = aws_organizations_account.this["libre-devops-prod"].role_name == "ManagementAccess" && aws_organizations_account.this["libre-devops-prod"].iam_user_access_to_billing == "DENY" && aws_organizations_account.this["libre-devops-prod"].create_govcloud == true
    error_message = "role_name, iam_user_access_to_billing and create_govcloud should pass through."
  }

  assert {
    condition     = aws_organizations_account.this["libre-devops-prod"].tags == tomap({ Environment = "Tst", Owner = "workloads", Purpose = "Production" })
    error_message = "The account's own tags should be merged over the module's tags."
  }

  assert {
    condition     = aws_organizations_account.this["libre-devops-prod"].timeouts.create == "20m" && aws_organizations_account.this["libre-devops-prod"].timeouts.update == "15m" && aws_organizations_account.this["libre-devops-prod"].timeouts.delete == "30m"
    error_message = "The timeouts should pass through."
  }
}

# The second block takes the same arguments as the first, so it gets the same test.
run "every_input_passes_through_without_protection" {
  command = plan

  variables {
    tags = { Environment = "Tst", Owner = "platform" }
    accounts = {
      "libre-devops-sandbox" = {
        email                      = "aws+libre-devops-sandbox@example.com"
        name                       = "Libre DevOps sandbox"
        parent_id                  = "r-ab12"
        role_name                  = "ManagementAccess"
        iam_user_access_to_billing = "DENY"
        create_govcloud            = true
        prevent_destroy            = false
        close_on_deletion          = true
        tags                       = { Owner = "workloads", Purpose = "Sandbox" }
        timeouts                   = { create = "20m", update = "15m", delete = "30m" }
      }
    }
  }

  expect_failures = [check.accounts_are_protected, check.accounts_are_not_closed_on_deletion]

  assert {
    condition     = toset(keys(aws_organizations_account.unprotected)) == toset(["libre-devops-sandbox"]) && length(aws_organizations_account.this) == 0
    error_message = "prevent_destroy = false should put the account in the block without prevent_destroy."
  }

  assert {
    condition     = aws_organizations_account.unprotected["libre-devops-sandbox"].name == "Libre DevOps sandbox" && aws_organizations_account.unprotected["libre-devops-sandbox"].email == "aws+libre-devops-sandbox@example.com" && aws_organizations_account.unprotected["libre-devops-sandbox"].parent_id == "r-ab12"
    error_message = "name, email and parent_id should pass through."
  }

  assert {
    condition     = aws_organizations_account.unprotected["libre-devops-sandbox"].role_name == "ManagementAccess" && aws_organizations_account.unprotected["libre-devops-sandbox"].iam_user_access_to_billing == "DENY" && aws_organizations_account.unprotected["libre-devops-sandbox"].create_govcloud == true
    error_message = "role_name, iam_user_access_to_billing and create_govcloud should pass through."
  }

  assert {
    condition     = aws_organizations_account.unprotected["libre-devops-sandbox"].close_on_deletion == true
    error_message = "close_on_deletion should pass through."
  }

  assert {
    condition     = aws_organizations_account.unprotected["libre-devops-sandbox"].tags == tomap({ Environment = "Tst", Owner = "workloads", Purpose = "Sandbox" })
    error_message = "The account's own tags should be merged over the module's tags."
  }

  assert {
    condition     = aws_organizations_account.unprotected["libre-devops-sandbox"].timeouts.create == "20m" && aws_organizations_account.unprotected["libre-devops-sandbox"].timeouts.update == "15m" && aws_organizations_account.unprotected["libre-devops-sandbox"].timeouts.delete == "30m"
    error_message = "The timeouts should pass through."
  }
}

# From here to "arguments_that_only_count_at_creation" the runs share a state of their own, so that
# the runs below start from an empty one.
run "outputs_hold_both_blocks" {
  command   = apply
  state_key = "two_accounts"

  # Two accounts with two ids, to show which block each output entry comes from.
  override_resource {
    target = aws_organizations_account.unprotected
    values = {
      id  = "111122223333"
      arn = "arn:aws:organizations::111122223333:account/o-ab12cd34ef/111122223333"
    }
  }

  variables {
    accounts = {
      "libre-devops-prod"    = { email = "aws+libre-devops-prod@example.com", parent_id = "ou-ab12-11111111", tags = { Environment = "Prd" } }
      "libre-devops-sandbox" = { email = "aws+libre-devops-sandbox@example.com", parent_id = "r-ab12", tags = { Environment = "Dev" }, prevent_destroy = false }
    }
  }

  expect_failures = [check.accounts_are_protected]

  assert {
    condition     = length(output.ids) == 2 && output.ids["libre-devops-prod"] == "444455556666" && output.ids["libre-devops-sandbox"] == "111122223333"
    error_message = "The ids output should hold the accounts of both blocks, by name."
  }

  assert {
    condition     = endswith(output.arns["libre-devops-prod"], "/444455556666") && endswith(output.arns["libre-devops-sandbox"], "/111122223333")
    error_message = "The arns output should hold the accounts of both blocks, by name."
  }

  assert {
    condition     = output.parent_ids["libre-devops-prod"] == "ou-ab12-11111111" && output.parent_ids["libre-devops-sandbox"] == "r-ab12"
    error_message = "The parent_ids output should hold the accounts of both blocks, by name."
  }

  assert {
    condition     = output.tags["libre-devops-prod"] == tomap({ Environment = "Prd" }) && output.tags["libre-devops-sandbox"] == tomap({ Environment = "Dev" })
    error_message = "The tags output should hold the accounts of both blocks, by name."
  }

  assert {
    condition     = issensitive(output.accounts) && nonsensitive(output.accounts["libre-devops-prod"].email == "aws+libre-devops-prod@example.com" && output.accounts["libre-devops-sandbox"].id == "111122223333")
    error_message = "The accounts output should hold the resources of both blocks, and be sensitive."
  }

  assert {
    condition     = nonsensitive(!contains(keys(output.accounts["libre-devops-prod"]), "status"))
    error_message = "The accounts output should leave out status, which is deprecated and would warn at every plan."
  }
}

# AWS never reports these three again, so a new value must not replace the account.
run "arguments_that_only_count_at_creation" {
  command   = plan
  state_key = "two_accounts"

  variables {
    accounts = {
      "libre-devops-prod" = {
        email                      = "aws+libre-devops-prod@example.com"
        name                       = "Libre DevOps production"
        parent_id                  = "r-ab12"
        role_name                  = "ManagementAccess"
        iam_user_access_to_billing = "DENY"
        create_govcloud            = true
      }
      "libre-devops-sandbox" = {
        email                      = "aws+libre-devops-sandbox@example.com"
        name                       = "Libre DevOps sandbox"
        parent_id                  = "ou-ab12-11111111"
        role_name                  = "ManagementAccess"
        iam_user_access_to_billing = "DENY"
        create_govcloud            = true
        prevent_destroy            = false
      }
    }
  }

  expect_failures = [check.accounts_are_protected]

  assert {
    condition = alltrue([
      for account in [aws_organizations_account.this["libre-devops-prod"], aws_organizations_account.unprotected["libre-devops-sandbox"]] :
      account.role_name == "OrganizationAccountAccessRole" && account.iam_user_access_to_billing == "ALLOW" && account.create_govcloud == false
    ])
    error_message = "A change to role_name, iam_user_access_to_billing or create_govcloud should be ignored once the account exists."
  }

  assert {
    condition     = aws_organizations_account.this["libre-devops-prod"].name == "Libre DevOps production" && aws_organizations_account.unprotected["libre-devops-sandbox"].name == "Libre DevOps sandbox"
    error_message = "A change to name should not be ignored."
  }

  assert {
    condition     = aws_organizations_account.this["libre-devops-prod"].parent_id == "r-ab12" && aws_organizations_account.unprotected["libre-devops-sandbox"].parent_id == "ou-ab12-11111111"
    error_message = "A change to parent_id should not be ignored."
  }
}

# The unit's id is not known until apply, which the validation of parent_id has to let through.
run "an_organizational_unit_made_in_the_same_apply" {
  command = plan

  module {
    source = "./tests/new_unit_caller"
  }

  assert {
    condition     = toset(output.accounts) == toset(["libre-devops-uat"])
    error_message = "An account whose parent_id is not known yet should plan."
  }
}

run "warns_without_accounts" {
  command = plan

  variables {
    accounts = {}
  }

  expect_failures = [check.has_accounts]
}

run "warns_when_an_account_is_not_protected" {
  command = plan

  variables {
    accounts = {
      "libre-devops-prod"    = { email = "aws+libre-devops-prod@example.com" }
      "libre-devops-sandbox" = { email = "aws+libre-devops-sandbox@example.com", prevent_destroy = false }
    }
  }

  expect_failures = [check.accounts_are_protected]
}

run "warns_when_an_account_is_closed_on_deletion" {
  command = plan

  variables {
    accounts = {
      "libre-devops-sandbox" = { email = "aws+libre-devops-sandbox@example.com", prevent_destroy = false, close_on_deletion = true }
    }
  }

  # Only an account that is not protected can be closed on deletion, so both checks warn.
  expect_failures = [check.accounts_are_protected, check.accounts_are_not_closed_on_deletion]
}

run "refuses_closing_a_protected_account" {
  command = plan

  variables {
    accounts = {
      "libre-devops-prod" = { email = "aws+libre-devops-prod@example.com", close_on_deletion = true }
    }
  }

  expect_failures = [var.accounts]
}

run "refuses_a_key_that_is_too_long_for_a_name" {
  command = plan

  variables {
    accounts = {
      "${join("", [for i in range(5) : "0123456789"])}1" = { email = "aws+long@example.com" }
    }
  }

  expect_failures = [var.accounts]
}

run "takes_a_name_of_fifty_characters" {
  command = plan

  variables {
    accounts = {
      "libre-devops-uat" = { email = "aws+libre-devops-uat@example.com", name = join("", [for i in range(5) : "0123456789"]) }
    }
  }

  assert {
    condition     = length(aws_organizations_account.this["libre-devops-uat"].name) == 50
    error_message = "A name of 50 characters should be taken."
  }
}

run "refuses_an_empty_name" {
  command = plan

  variables {
    accounts = {
      "libre-devops-uat" = { email = "aws+libre-devops-uat@example.com", name = "" }
    }
  }

  expect_failures = [var.accounts]
}

run "refuses_a_name_that_is_not_ascii" {
  command = plan

  variables {
    accounts = {
      "libre-devops-uat" = { email = "aws+libre-devops-uat@example.com", name = "Libre DevOps café" }
    }
  }

  expect_failures = [var.accounts]
}

run "refuses_an_email_that_is_too_long" {
  command = plan

  variables {
    accounts = {
      "libre-devops-uat" = { email = "aws+${join("", [for i in range(5) : "0123456789"])}@example.com" }
    }
  }

  expect_failures = [var.accounts]
}

run "refuses_an_email_that_is_too_short" {
  command = plan

  variables {
    accounts = {
      "libre-devops-uat" = { email = "a@b.c" }
    }
  }

  expect_failures = [var.accounts]
}

run "refuses_an_email_without_a_domain" {
  command = plan

  variables {
    accounts = {
      "libre-devops-uat" = { email = "libre-devops-uat" }
    }
  }

  expect_failures = [var.accounts]
}

run "refuses_an_email_without_a_dot_in_the_domain" {
  command = plan

  variables {
    accounts = {
      "libre-devops-uat" = { email = "aws+libre-devops-uat@example" }
    }
  }

  expect_failures = [var.accounts]
}

run "refuses_an_email_with_a_character_aws_does_not_take" {
  command = plan

  variables {
    accounts = {
      "libre-devops-uat" = { email = "aws&libre-devops-uat@example.com" }
    }
  }

  expect_failures = [var.accounts]
}

run "refuses_an_email_that_begins_with_a_dot" {
  command = plan

  variables {
    accounts = {
      "libre-devops-uat" = { email = ".libre-devops-uat@example.com" }
    }
  }

  expect_failures = [var.accounts]
}

run "refuses_two_accounts_with_one_email" {
  command = plan

  variables {
    accounts = {
      "libre-devops-uat"  = { email = "aws@example.com" }
      "libre-devops-prod" = { email = "AWS@example.com" }
    }
  }

  expect_failures = [var.accounts]
}

run "refuses_an_account_id_as_parent" {
  command = plan

  variables {
    accounts = {
      "libre-devops-uat" = { email = "aws+libre-devops-uat@example.com", parent_id = "111122223333" }
    }
  }

  expect_failures = [var.accounts]
}

run "refuses_an_arn_as_parent" {
  command = plan

  variables {
    accounts = {
      "libre-devops-uat" = { email = "aws+libre-devops-uat@example.com", parent_id = "arn:aws:organizations::111122223333:ou/o-ab12cd34ef/ou-ab12-11111111" }
    }
  }

  expect_failures = [var.accounts]
}

run "refuses_a_role_name_with_a_space" {
  command = plan

  variables {
    accounts = {
      "libre-devops-uat" = { email = "aws+libre-devops-uat@example.com", role_name = "Management Access" }
    }
  }

  expect_failures = [var.accounts]
}

run "refuses_a_billing_setting_aws_does_not_have" {
  command = plan

  variables {
    accounts = {
      "libre-devops-uat" = { email = "aws+libre-devops-uat@example.com", iam_user_access_to_billing = "allow" }
    }
  }

  expect_failures = [var.accounts]
}
