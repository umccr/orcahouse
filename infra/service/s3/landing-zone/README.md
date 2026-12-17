# Landing Zone Bucket

This stack provisions the S3 bucket for OrcaHouse data landing zone purpose.

Short name: the `lz` bucket.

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
