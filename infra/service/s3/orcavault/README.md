# OrcaVault Warehouse Bucket

This stack provisions the S3 bucket for OrcaVault data mart purpose.

The buckets are used for Redshift warehouse UNLOAD target.

Short name: the `orcavault warehouse` bucket.

## Deploy

```
export AWS_PROFILE=unimelb-warehouse-prod-admin

terraform init
terraform plan
terraform apply
```
