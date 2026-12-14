terraform {
  required_version = ">= 1.15.0"

  backend "s3" {
    bucket       = "terraform-states-363226301494-ap-southeast-2-an"
    key          = "115253169271/orcahouse/service/glue-crawler/orcavault-db/environments/prod/terraform.tfstate"
    region       = "ap-southeast-2"
    use_lockfile = true
    encrypt      = true
  }

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "6.43.0"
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

# ---

data "aws_s3_bucket" "orcavault" {
  bucket = "orcavault-prod-warehouse-115253169271-ap-southeast-2-an"
}

module "glue_crawler_mart" {
  source = "../../modules/glue_crawler"

  environment     = "prod"
  bucket_name     = data.aws_s3_bucket.orcavault.bucket
  database_prefix = "orcavault"
  name_prefix     = "orcavault-db"
  schema          = "mart"
}
