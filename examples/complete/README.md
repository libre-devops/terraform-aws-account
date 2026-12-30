<!--
  Header for the complete example README. Edit this file, then run `just docs`
  (or ./Sort-LdoTerraform.ps1 -IncludeExamples) to regenerate the section between the markers.
  The example's main.tf is embedded into the README automatically (see .terraform-docs.yml).
-->
<div align="center">
  <a href="https://libredevops.org">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://libredevops.org/assets/libre-devops-white.png">
      <img alt="Libre DevOps" src="https://libredevops.org/assets/libre-devops-black.png" width="200">
    </picture>
  </a>
</div>

# Complete example

> **Warning:** applying this makes two real AWS accounts, which stay for about 90 days after they are
> closed. Read it, but do not apply it to try the module. See
> [Trying it](../../README.md#trying-it).

Two accounts, each in an organizational unit made in the same call, with tags. `libre-devops-prod` is
protected. `libre-devops-sandbox` is not, and closes when it is taken out of `accounts`. It needs the
management account of an organisation.

[![Terraform Registry](https://img.shields.io/badge/registry-libre--devops-7B42BC?logo=terraform&logoColor=white)](https://registry.terraform.io/namespaces/libre-devops)

<!-- BEGIN_TF_DOCS -->
## Example configuration

```hcl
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
```

## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.17.0, < 2.0.0 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | >= 6.0.0, < 7.0.0 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_aws"></a> [aws](#provider\_aws) | >= 6.0.0, < 7.0.0 |

## Modules

| Name | Source | Version |
| ---- | ------ | ------- |
| <a name="module_account"></a> [account](#module\_account) | ../../ | n/a |
| <a name="module_ou"></a> [ou](#module\_ou) | libre-devops/organizational-unit/aws | ~> 6.0 |
| <a name="module_tags"></a> [tags](#module\_tags) | libre-devops/tags/aws | ~> 6.0 |

## Resources

| Name | Type |
| ---- | ---- |
| [aws_organizations_organization.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/organizations_organization) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_deployed_branch"></a> [deployed\_branch](#input\_deployed\_branch) | Git branch the deployment came from. Auto-filled in CI from TF\_VAR\_deployed\_branch. | `string` | `""` | no |
| <a name="input_deployed_repo"></a> [deployed\_repo](#input\_deployed\_repo) | Repository URL the deployment came from. Auto-filled in CI from TF\_VAR\_deployed\_repo. | `string` | `""` | no |
| <a name="input_loc"></a> [loc](#input\_loc) | Outfix: short AWS region code used in resource names (for example euw2). | `string` | `"euw2"` | no |
| <a name="input_regions"></a> [regions](#input\_regions) | Map of short region codes to AWS region names. | `map(string)` | <pre>{<br/>  "eun1": "eu-north-1",<br/>  "euw1": "eu-west-1",<br/>  "euw2": "eu-west-2",<br/>  "use1": "us-east-1"<br/>}</pre> | no |
| <a name="input_short"></a> [short](#input\_short) | Infix: short product code used in resource names. | `string` | `"ldo"` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_account_names"></a> [account\_names](#output\_account\_names) | The names of the accounts. |
| <a name="output_organizational_unit_ids"></a> [organizational\_unit\_ids](#output\_organizational\_unit\_ids) | Map of organizational unit path to id. |
<!-- END_TF_DOCS -->
