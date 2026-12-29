terraform {
  required_version = ">= 1.10.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 4.0"
    }
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = var.finops_tags.project
      Environment = var.finops_tags.environment
      CostCenter  = var.finops_tags.cost_center
      ManagedBy   = "Terraform"
    }
  }
}

provider "aws" {
  alias  = "dr"
  region = var.dr_aws_region

  default_tags {
    tags = {
      Project     = var.finops_tags.project
      Environment = "DR"
      CostCenter  = var.finops_tags.cost_center
      ManagedBy   = "Terraform"
    }
  }
}

provider "cloudflare" {
}
