# OrcaHouse Cache Bucket

This stack creates orcahouse cache buckets for some intermediate files for a short-term storage purpose.

e.g. ETL pipeline temp files, Athena query results, etc.

Short name: the `cache` bucket.

## Deploy

```
export AWS_PROFILE=unimelb-warehouse-prod-admin

terraform init
terraform plan
terraform apply
```
