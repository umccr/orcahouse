# Glue crawler for orcavault-db

The mart crawler, `orcavault-db-<env>-mart-crawler`, which crawls the Parquet that the
OrcaVault run's Redshift UNLOAD writes to the `orcavault` bucket into the Glue database
`orcavault_<env>_mart`.

## Roots

`environments/dev` and `environments/prod`, each using `modules/glue_crawler`.

## Deploy

```
export AWS_PROFILE=unimelb-warehouse-prod-admin

cd environments/<env>
terraform init
terraform plan
terraform apply
```
