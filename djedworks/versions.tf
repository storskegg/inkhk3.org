terraform {
  required_version = ">= 1.11"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0" # the lock file pins 6.27.0
    }
  }
}

provider "aws" {
  region              = "us-east-2"
  allowed_account_ids = ["076479453187"]

  default_tags {
    tags = {
      env   = "site"
      owner = "web"
    }
  }
}

# CloudFront requires its ACM certificate in us-east-1.
provider "aws" {
  alias               = "acm"
  region              = "us-east-1"
  allowed_account_ids = ["076479453187"]

  default_tags {
    tags = {
      env   = "site"
      owner = "web"
    }
  }
}
