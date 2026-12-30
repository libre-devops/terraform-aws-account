locals {
  region = lookup(var.regions, var.loc, "eu-west-2")

  ou_name = "ou-${var.short}-${terraform.workspace}-account-001"
}

data "aws_organizations_organization" "current" {}

module "tags" {
  source  = "libre-devops/tags/aws"
  version = "~> 6.0"

  environment = "prd"
  cost_centre = "1888/67"
  owner       = "platform@example.com"

  deployed_branch = var.deployed_branch
  deployed_repo   = var.deployed_repo

  additional_tags = {
    Application = "terraform-aws-account"
    ManagedBy   = "Terraform"
  }
}

# The units the accounts go in, under the organisation's root.
module "ou" {
  source  = "libre-devops/organizational-unit/aws"
  version = "~> 6.0"

  parent_id = data.aws_organizations_organization.current.roots[0].id
  tags      = module.tags.tags

  organizational_units = {
    (local.ou_name)              = {}
    "${local.ou_name}/Prod"      = { tags = { Environment = "Prd" } }
    "${local.ou_name}/Sandboxes" = { tags = { Environment = "Dev" } }
  }
}

# Complete call: a protected account and one that may be closed, each in an organizational unit. The
# emails must be ones you can read, and ones that no AWS account has used before.
module "account" {
  source = "../../"

  tags = module.tags.tags

  accounts = {
    # Protected, which is the default: Terraform refuses to close it, remove it or replace it.
    "libre-devops-prod" = {
      email     = "aws+libre-devops-prod@example.com"
      parent_id = module.ou.ids["${local.ou_name}/Prod"]
      tags      = { Purpose = "Workloads" }
    }

    # Not protected: taking it out of this map closes it, for good after 90 days.
    "libre-devops-sandbox" = {
      email             = "aws+libre-devops-sandbox@example.com"
      parent_id         = module.ou.ids["${local.ou_name}/Sandboxes"]
      prevent_destroy   = false
      close_on_deletion = true
      tags              = { Environment = "Dev", Purpose = "Experiments" }
    }
  }
}
