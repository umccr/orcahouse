terraform {
  required_version = ">= 1.15.0"

  backend "s3" {
    bucket       = "terraform-states-363226301494-ap-southeast-2-an"
    key          = "115253169271/orcahouse/service/aurora/environments/prod/terraform.tfstate"
    region       = "ap-southeast-2"
    use_lockfile = true
    encrypt      = true
  }

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "6.45.0"
    }
  }
}

provider "aws" {
  region = "ap-southeast-2"

  default_tags {
    tags = {
      "umccr-org:Product" = "OrcaHouse"
      "umccr-org:Creator" = "Terraform"
      "umccr-org:Service" = "OrcaHouse"
      "umccr-org:Source"  = "https://github.com/umccr/orcahouse"
    }
  }
}

module "aurora" {
  source = "../../modules/aurora"

  stack_name              = "orcanexus"
  environment             = "prod"
  min_capacity            = 0.5 # always on: above 0 ACU, the cluster never auto-pauses
  max_capacity            = 2.0
  engine_version          = "18.6"
  backup_retention_period = 7
  deletion_protection     = true
  skip_final_snapshot     = false
}
