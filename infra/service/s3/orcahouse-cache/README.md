# OrcaHouse Cache Bucket

This stack creates orcahouse cache buckets for some intermediate files for a short-term storage purpose.

e.g. ETL pipeline temp files, Athena query results, etc.

Short name: the `cache` bucket.

## Roots

One root per environment, `environments/dev` and `environments/prod`, each with its own state
([decision 0003](../../../../docs/decisions/0003-environment-directories-no-workspaces.md)).

## Deploy

In the environment's directory, dev first:

```
export AWS_PROFILE=unimelb-warehouse-prod-admin

cd environments/<env>
terraform init
terraform plan
terraform apply
```
