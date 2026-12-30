<!--
  Keep the title and badges OUTSIDE the centered <div>: the Terraform Registry's markdown renderer
  does not parse markdown inside an HTML block, so a # heading or [![badge]] in the div renders as
  literal text on the registry. Only the logo (HTML) goes in the div.
-->
<div align="center">
  <a href="https://libredevops.org">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://libredevops.org/assets/libre-devops-white.png">
      <img alt="Libre DevOps" src="https://libredevops.org/assets/libre-devops-black.png" width="300">
    </picture>
  </a>
</div>

# Terraform AWS Account

Member accounts of an AWS Organizations organisation, which Terraform refuses to lose by accident.

[![CI](https://github.com/libre-devops/terraform-aws-account/actions/workflows/ci.yml/badge.svg)](https://github.com/libre-devops/terraform-aws-account/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/libre-devops/terraform-aws-account?sort=semver&label=release)](https://github.com/libre-devops/terraform-aws-account/releases/latest)
[![Terraform Registry](https://img.shields.io/badge/registry-libre--devops-7B42BC?logo=terraform&logoColor=white)](https://registry.terraform.io/namespaces/libre-devops)
[![License](https://img.shields.io/github/license/libre-devops/terraform-aws-account)](./LICENSE)

---

## Overview

An AWS account holds resources, and is the boundary for access and cost. This module makes accounts
in an organisation, keyed by name, and puts each one in the root or in an organizational unit. It
runs in the organisation's management account. Only `email` is required.

| Setting | Default | Why |
|---------|---------|-----|
| `prevent_destroy` | `true` | An account holds everything inside it. Terraform refuses a plan that would close it, remove it or replace it. |
| `close_on_deletion` | `false` | Closing an account is permanent after 90 days. It has to be asked for, and `prevent_destroy` has to be off as well. |
| `role_name` | `OrganizationAccountAccessRole` | [The role](https://docs.aws.amazon.com/organizations/latest/userguide/orgs_manage_accounts_access.html) with administrator permissions that people in the management account assume to get in. |
| `iam_user_access_to_billing` | `ALLOW` | IAM users and roles that have the permissions can read the account's bill. With `DENY` only its root user can. |

The module warns at plan when an account is not protected, or is closed on deletion.

The outputs are `ids`, `arns`, `parent_ids` and `tags`, each a map keyed by account name, and
`accounts`, the full resources. That one is sensitive, because it holds the email addresses.

### Before you make one

- An [email address](https://docs.aws.amazon.com/organizations/latest/APIReference/API_CreateAccount.html)
  belongs to one AWS account. It
  [cannot be used again](https://docs.aws.amazon.com/accounts/latest/reference/manage-acct-closing.html)
  after that account is closed, so do not spend a good one on a test.
- An organisation holds [10 accounts](https://docs.aws.amazon.com/organizations/latest/userguide/orgs_reference_limits.html)
  by default, and a new one may hold fewer. Service Quotas raises it. AWS makes five at a time, so
  apply more than that with `-parallelism=5`.
- A new account has [no root user credentials](https://docs.aws.amazon.com/IAM/latest/UserGuide/id_root-enable-root-access.html).
  With central root access, which
  [terraform-aws-organization](https://github.com/libre-devops/terraform-aws-organization) turns on
  by default, the management account does the few root-only tasks instead.
- An account costs nothing: AWS Organizations has
  [no charge](https://aws.amazon.com/organizations/faqs/). What runs in the account is billed to the
  [management account](https://docs.aws.amazon.com/awsaccountbilling/latest/aboutv2/consolidated-billing.html).

### What the protection does not cover

- **Deleting the whole `module` block.** `prevent_destroy` goes with it, and Terraform plans to remove
  or close every account. [Stop managing](#existing-accounts) the accounts first.
- **Turning `prevent_destroy` on** for an account that was made without it. On its own that change
  destroys the account. [Move it in the state](#turning-protection-on-or-off) first.
- **Anything done outside Terraform.** An account that was closed in the console drops out of the
  state, and the next plan wants to make it again: take it out of `accounts`.

### Changing an account

- **Name**: set `name` and leave the key alone, because a new key is a new account.
- **Email**: a new `email` here means a new account.
  [Change it in AWS](https://docs.aws.amazon.com/accounts/latest/reference/manage-acct-update-root-user-email.html#root-user-email-orgs)
  first, then here, and the plan has nothing to do.
- **Organizational unit**: change `parent_id` and the account moves. The policies it inherits change with it.
- **`role_name`, `iam_user_access_to_billing` and `create_govcloud`** count only when the account is
  made. A later change here does nothing, and the plan does not show it.

To [rename an account](https://docs.aws.amazon.com/accounts/latest/APIReference/API_PutAccountName.html)
or change its email from the management account, the organisation has to trust `account.amazonaws.com`:
add it to `aws_service_access_principals` in terraform-aws-organization.

A new account starts in the root and is then moved to `parent_id`. If the move fails, the account
exists but Terraform marks it tainted, and wants to replace it. Correct `parent_id`, then run
`terraform untaint` on its address.

### Turning protection on or off

Terraform takes no variable for `prevent_destroy`, so protected accounts are in one resource block and
the others in a second. For an account that exists, change the input and move it in the state, in the
order below. Every plan in between is then refused. The plan at the end must add and destroy nothing.

To take the protection off, set `prevent_destroy = false`, then:

```bash
terraform state mv \
  'module.account.aws_organizations_account.this["libre-devops-uat"]' \
  'module.account.aws_organizations_account.unprotected["libre-devops-uat"]'
```

To put it on, run this **before** you change the input:

```bash
terraform state mv \
  'module.account.aws_organizations_account.unprotected["libre-devops-uat"]' \
  'module.account.aws_organizations_account.this["libre-devops-uat"]'
```

### Closing or removing an account

Take the protection off as above, choose `close_on_deletion`, and apply once so that the state holds
it. Then take the account out of `accounts` and apply again.

- `close_on_deletion = true`
  [closes the account](https://docs.aws.amazon.com/accounts/latest/reference/manage-acct-closing.html).
  AWS Support can reopen it for 90 days. After that it is gone, with everything in it. Until then it
  stays in the organisation and counts towards the number of accounts. In any 30 days you can close
  [250 accounts or 20% of them](https://docs.aws.amazon.com/organizations/latest/userguide/orgs_reference_limits.html),
  whichever is more, up to 1,000.
- `close_on_deletion = false` removes the account from the organisation, and it carries on as an
  account of its own.
  [AWS refuses](https://docs.aws.amazon.com/organizations/latest/userguide/orgs_manage_accounts_remove.html)
  until the account has a payment method, verified contact details and a support plan of its own, and
  is at least four days old.

### Existing accounts

To bring in an account that is already in the organisation, add it to `accounts` with the email it has
now, then import it. The plan that follows must destroy nothing.

```bash
terraform import 'module.account.aws_organizations_account.this["libre-devops-uat"]' 444455556666
```

To stop managing an account and leave it as it is, take it out of the state, then out of `accounts`:

```bash
terraform state rm 'module.account.aws_organizations_account.this["libre-devops-uat"]'
```

### Trying it

There is no live test of this module in CI, and no pipeline applies the examples: an account cannot
be made and thrown away. A plan makes nothing, so try the module with one, signed in to the
management account:

```bash
cd examples/minimal
cp backend_override.tf.example backend_override.tf
terraform init
terraform plan
```

## Azure equivalent

| Azure | AWS | Notes |
|-------|-----|-------|
| Azure subscription | AWS account | Both hold resources and are the boundary for access and cost. An AWS account also has a root user, with an email address of its own. |
| Subscription in a management group | Account in an organizational unit (`parent_id`) | The units are in [terraform-aws-organizational-unit](https://github.com/libre-devops/terraform-aws-organizational-unit). |
| Azure role assignment at subscription scope | Account assignment of a permission set | Not in this module. See [terraform-aws-permission-set](https://github.com/libre-devops/terraform-aws-permission-set). |
| None | `OrganizationAccountAccessRole` | The way in from the management account, made with every new account. |
| Microsoft Entra tenant | AWS Organizations organisation | Not in this module. See [terraform-aws-organization](https://github.com/libre-devops/terraform-aws-organization). |

There is no Libre DevOps Azure module for subscriptions.

## Usage

```hcl
module "account" {
  source  = "libre-devops/account/aws"
  version = "~> 6.0"

  tags = module.tags.tags

  accounts = {
    "libre-devops-uat" = {
      email     = "aws+libre-devops-uat@example.com"
      parent_id = module.ou.ids["Workloads/Non production"]
    }
    "libre-devops-prod" = {
      email     = "aws+libre-devops-prod@example.com"
      parent_id = module.ou.ids["Workloads/Production"]
    }
  }
}
```

## Examples

CI does not apply them. Applying one makes real AWS accounts.

- [`examples/minimal`](./examples/minimal) - one protected account in the organisation's root.
- [`examples/complete`](./examples/complete) - a protected account and one that may be closed, each in
  an organizational unit, with tags.

## Terraform policy

[`policies`](./policies) holds a [Terraform policy](https://developer.hashicorp.com/terraform/policy) for
the resource this module manages. In an HCP Terraform or Terraform Enterprise policy set it checks
every plan, whichever module or resource block a resource comes from.

| Policy | Resource | What it asks for |
|--------|----------|------------------|
| `not_closed_on_deletion` | `aws_organizations_account` | Set `close_on_deletion` to `false`, so that destroying the resource does not close the account. |

It warns and never stops a run, and the module works the same without it. To use it, copy the folder
at a release tag into the repository behind your policy set, and raise `enforcement_level` if it should
stop a run. It needs Terraform 1.17 or later. `just policy` checks it with
[`tfpolicy`](https://developer.hashicorp.com/terraform/policy/install), and the
[Terraform policy standards](https://libredevops.org/docs/documents/terraform-policy-standards) say how
policies are written.

## Developing

Local work needs **PowerShell 7+** and **[`just`](https://github.com/casey/just)**, because the recipes
wrap the [LibreDevOpsHelpers](https://www.powershellgallery.com/packages/LibreDevOpsHelpers)
PowerShell module (the same engine the `libre-devops/terraform-aws` action runs in CI). Install
just with `brew install just`, or `uv tool add rust-just` then `uv run just <recipe>`.

Run `just` to list recipes: `just update-ldo-pwsh` (install or force-update LibreDevOpsHelpers from
PSGallery), `just validate`, `just scan` (Trivy only), `just pwsh-analyze` (PSScriptAnalyzer only),
`just schema-coverage` (every provider argument and block exposed; needs uv), `just plan`,
`just apply`, `just destroy`, `just test`, `just policy` (the Terraform policies and their tests; needs
tfpolicy), and `just docs` (the plan/apply/destroy recipes mirror the action). There is no `just e2e`:
an account cannot be made and thrown away. Releasing is also `just`:
`just increment-release [patch|minor|major]` bumps, tags, and publishes a GitHub release, and the
Terraform Registry picks up the tag.

## Security scan exceptions

This module is scanned with [Trivy](https://github.com/aquasecurity/trivy); HIGH and CRITICAL
findings fail the build. Any waiver is a deliberate, reviewed decision, never a way to quiet a
finding that should be fixed. Waivers live in [`.trivyignore.yaml`](./.trivyignore.yaml) (the
machine-applied source of truth, passed to Trivy with `--ignorefile`) and are mirrored in the table
below so the reason is auditable.

| Trivy ID | Resource | Finding | Justification |
|----------|----------|---------|---------------|
| _None_   |          |         |               |

To add an exception: add an entry to `.trivyignore.yaml` (`id`, optional `paths` to scope it, and a
`statement` recording why), then add a matching row here. Both the file and this table are reviewed
in the pull request.

## Reference

The Requirements, Providers, Inputs, Outputs, and Resources below are generated by `terraform-docs`.

<!-- BEGIN_TF_DOCS -->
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

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [aws_organizations_account.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/organizations_account) | resource |
| [aws_organizations_account.unprotected](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/organizations_account) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_accounts"></a> [accounts](#input\_accounts) | Member accounts to create in the organisation, keyed by account name. The account that runs this<br/>must be the organisation's management account.<br/><br/>Making an account:<br/>- email: the address of the account's root user. One address belongs to one AWS account, and stays<br/>  taken after the account is closed. Changing it here would make a new account, so change it in<br/>  AWS first and then here.<br/>- name: the account's name, when it is not the key. 1 to 50 characters. An account is renamed by<br/>  setting this and leaving the key alone: a new key is a new account.<br/>- parent\_id: the root (r-...) or the organizational unit (ou-...) the account sits in. Unset, a new<br/>  account stays in the root, and Terraform does not notice when somebody moves it. Changing it<br/>  moves the account.<br/>- role\_name (OrganizationAccountAccessRole): the role AWS makes in the new account, with<br/>  administrator permissions, for the management account to assume.<br/>- iam\_user\_access\_to\_billing (ALLOW): with ALLOW, IAM users and roles that have the permissions can<br/>  read the account's bill. With DENY only its root user can.<br/>- create\_govcloud (false): make a paired AWS GovCloud (US) account as well.<br/><br/>AWS takes role\_name, iam\_user\_access\_to\_billing and create\_govcloud only when it makes the account.<br/>Changing one later does nothing, and the plan does not show it.<br/><br/>Losing an account:<br/>- prevent\_destroy (true): Terraform refuses a plan that would close the account, remove it from the<br/>  organisation or replace it. Deleting the whole module block takes this protection with it.<br/>  Changing it on an account that exists needs terraform state mv as well, in the order the README<br/>  gives. Without that, a change from false to true destroys the account.<br/>- close\_on\_deletion (false): what a destroy does when prevent\_destroy is false. true closes the<br/>  account. false removes it from the organisation, which AWS refuses until the account has its own<br/>  payment method and contact details.<br/><br/>tags are added to the module's tags. timeouts takes create, update and delete; each one left unset<br/>uses the provider's default. | <pre>map(object({<br/>    email     = string<br/>    name      = optional(string)<br/>    parent_id = optional(string)<br/><br/>    role_name                  = optional(string, "OrganizationAccountAccessRole")<br/>    iam_user_access_to_billing = optional(string, "ALLOW")<br/>    create_govcloud            = optional(bool, false)<br/><br/>    prevent_destroy   = optional(bool, true)<br/>    close_on_deletion = optional(bool, false)<br/><br/>    tags = optional(map(string), {})<br/><br/>    timeouts = optional(object({<br/>      create = optional(string)<br/>      update = optional(string)<br/>      delete = optional(string)<br/>    }), {})<br/>  }))</pre> | `{}` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags to apply to every account. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_accounts"></a> [accounts](#output\_accounts) | Map of account name to the aws\_organizations\_account resource, without its deprecated status attribute. Sensitive: it holds the email address of every account. |
| <a name="output_arns"></a> [arns](#output\_arns) | Map of account name to ARN. |
| <a name="output_ids"></a> [ids](#output\_ids) | Map of account name to the 12 digit account id: the target of a policy or of a permission set, or the account in a role's ARN. |
| <a name="output_parent_ids"></a> [parent\_ids](#output\_parent\_ids) | Map of account name to the id of the root or organizational unit the account is in. |
| <a name="output_tags"></a> [tags](#output\_tags) | Map of account name to the tags on the account. |
<!-- END_TF_DOCS -->
