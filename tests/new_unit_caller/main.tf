# Test helper, not part of the module: a caller that makes the organizational unit in the same apply
# as the account. terraform_data stands in for the unit, because its output is not known until apply.
# Used by tests/defaults.tftest.hcl.

terraform {
  required_version = ">= 1.17.0, < 2.0.0"

  # Declared here so that the test's mocked provider is the one used. Without it Terraform starts
  # the real provider, which looks for credentials.
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
  }
}

resource "terraform_data" "unit" {
  input = "ou-ab12-11111111"
}

module "account" {
  source = "../../"

  accounts = {
    "libre-devops-uat" = {
      email     = "aws+libre-devops-uat@example.com"
      parent_id = terraform_data.unit.output
    }
  }
}

output "accounts" {
  value = keys(module.account.ids)
}
