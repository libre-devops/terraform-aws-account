terraform {
  required_version = ">= 1.17.0, < 2.0.0"

  required_providers {
    # Every argument is in 6.0.0, and so is renaming an account in place.
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.0.0, < 7.0.0"
    }
  }
}
