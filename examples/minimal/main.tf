locals {
  region = lookup(var.regions, var.loc, "eu-west-2")
}

# Minimal call: one account in the organisation's root, protected from being closed, removed or
# replaced. The email must be one you can read, and one that no AWS account has used before.
module "account" {
  source = "../../"

  accounts = {
    "libre-devops-uat" = {
      email = "aws+libre-devops-uat@example.com"
    }
  }
}
