terraform {
  required_version = ">= 1.13, < 2"
  backend "local" {
    path = "terraform.tfstate"
  }
  required_providers {
    pritunl = {
      source  = "disc/pritunl"
      version = "0.8.8"
    }

    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  profile             = "awslab"
  region              = "eu-central-1"
  allowed_account_ids = ["768814603451"]

  default_tags {
    tags = {
      Project = "aws-lab"
      Stack   = "pritunl-ha"
    }
  }
}

# HA Host 1 via the local SSM forward only.
provider "pritunl" {
  url      = "https://127.0.0.1:18443"
  token    = var.pritunl_api_token
  secret   = var.pritunl_api_secret
  insecure = true
}
