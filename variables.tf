variable "accounts" {
  description = <<-EOT
    Member accounts to create in the organisation, keyed by account name. The account that runs this
    must be the organisation's management account.

    Making an account:
    - email: the address of the account's root user. One address belongs to one AWS account, and stays
      taken after the account is closed. Changing it here would make a new account, so change it in
      AWS first and then here.
    - name: the account's name, when it is not the key. 1 to 50 characters. An account is renamed by
      setting this and leaving the key alone: a new key is a new account.
    - parent_id: the root (r-...) or the organizational unit (ou-...) the account sits in. Unset, a new
      account stays in the root, and Terraform does not notice when somebody moves it. Changing it
      moves the account.
    - role_name (OrganizationAccountAccessRole): the role AWS makes in the new account, with
      administrator permissions, for the management account to assume.
    - iam_user_access_to_billing (ALLOW): with ALLOW, IAM users and roles that have the permissions can
      read the account's bill. With DENY only its root user can.
    - create_govcloud (false): make a paired AWS GovCloud (US) account as well.

    AWS takes role_name, iam_user_access_to_billing and create_govcloud only when it makes the account.
    Changing one later does nothing, and the plan does not show it.

    Losing an account:
    - prevent_destroy (true): Terraform refuses a plan that would close the account, remove it from the
      organisation or replace it. Deleting the whole module block takes this protection with it.
      Changing it on an account that exists needs terraform state mv as well, in the order the README
      gives. Without that, a change from false to true destroys the account.
    - close_on_deletion (false): what a destroy does when prevent_destroy is false. true closes the
      account. false removes it from the organisation, which AWS refuses until the account has its own
      payment method and contact details.

    tags are added to the module's tags. timeouts takes create, update and delete; each one left unset
    uses the provider's default.
  EOT
  type = map(object({
    email     = string
    name      = optional(string)
    parent_id = optional(string)

    role_name                  = optional(string, "OrganizationAccountAccessRole")
    iam_user_access_to_billing = optional(string, "ALLOW")
    create_govcloud            = optional(bool, false)

    prevent_destroy   = optional(bool, true)
    close_on_deletion = optional(bool, false)

    tags = optional(map(string), {})

    timeouts = optional(object({
      create = optional(string)
      update = optional(string)
      delete = optional(string)
    }), {})
  }))
  default  = {}
  nullable = false

  validation {
    condition     = alltrue([for name in [for key, a in var.accounts : a.name == null ? key : a.name] : length(name) <= 50 && can(regex("^[ -~]+$", name))])
    error_message = "Each account's name (its key, or name when that is set) must be 1 to 50 characters, all of them printable ASCII."
  }

  validation {
    condition     = alltrue([for a in values(var.accounts) : length(a.email) >= 6 && length(a.email) <= 64])
    error_message = "Each account's email must be 6 to 64 characters."
  }

  validation {
    condition     = alltrue([for a in values(var.accounts) : can(regex("^[A-Za-z0-9!#$*+/=?^_`{}~-][A-Za-z0-9!#$*+./=?^_`{}~-]*@[A-Za-z0-9][A-Za-z0-9.-]*\\.[A-Za-z0-9.-]*[A-Za-z0-9]$", a.email))])
    error_message = "Each account's email must be a plain address such as aws+prod@example.com: ASCII, one @, a domain with a dot in it, and before the @ no leading dot, no white space and none of \" ' ( ) < > [ ] : ; , \\ | % &."
  }

  validation {
    condition     = length(distinct([for a in values(var.accounts) : lower(a.email)])) == length(var.accounts)
    error_message = "Two accounts have the same email. An email address belongs to one AWS account: give each its own, such as aws+uat@example.com and aws+prod@example.com."
  }

  validation {
    condition     = alltrue([for a in values(var.accounts) : a.parent_id == null ? true : can(regex("^(r-[0-9a-z]{4,32}|ou-[0-9a-z]{4,32}-[0-9a-z]{8,32})$", a.parent_id))])
    error_message = "An account's parent_id must be the id of a root (r-...) or of an organizational unit (ou-...), not an ARN or an account id."
  }

  validation {
    condition     = alltrue([for a in values(var.accounts) : can(regex("^[A-Za-z0-9_+=,.@-]{1,64}$", a.role_name))])
    error_message = "An account's role_name must be 1 to 64 letters, digits and _ + = , . @ - characters."
  }

  validation {
    condition     = alltrue([for a in values(var.accounts) : contains(["ALLOW", "DENY"], a.iam_user_access_to_billing)])
    error_message = "An account's iam_user_access_to_billing must be ALLOW or DENY."
  }

  validation {
    condition     = alltrue([for a in values(var.accounts) : !(a.close_on_deletion && a.prevent_destroy)])
    error_message = "An account has close_on_deletion = true and prevent_destroy = true, so it could never be closed. Set prevent_destroy = false as well. An account that exists already also needs terraform state mv: see the README."
  }
}

variable "tags" {
  description = "Tags to apply to every account."
  type        = map(string)
  default     = {}
  nullable    = false
}
