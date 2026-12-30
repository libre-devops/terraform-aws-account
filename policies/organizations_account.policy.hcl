# The safe default of this module's accounts. In an HCP Terraform or Terraform Enterprise policy set it
# checks every aws_organizations_account in a plan, whichever module or resource block it comes from.
policy {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.0.0, < 7.0.0"
    }
  }
}

resource_policy "aws_organizations_account" "not_closed_on_deletion" {
  enforcement_level = "advisory"

  enforce {
    # The provider uses false when the argument is left out.
    condition     = attrs.close_on_deletion != null ? attrs.close_on_deletion == false : true
    error_message = "Set close_on_deletion to false, so that destroying the resource does not close the AWS account and everything in it. Leave this warning for an account that is meant to be closed."
  }
}
