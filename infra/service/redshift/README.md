# Redshift Serverless

The Redshift Serverless namespace and workgroup per environment, `orcahouse-<env>`, where the
OrcaVault run builds the `orcavault` database. The namespace role `<env>-redshift-namespace-role`
reads the data lake through Lake Formation and writes the mart unload.

## Roots

`environments/dev` and `environments/prod`, each using `modules/redshift-serverless`.

## Deploy

```
export AWS_PROFILE=unimelb-warehouse-prod-admin

cd environments/<env>
terraform init
terraform plan
terraform apply
```

## Limits

- **Query time limit.** Each workgroup stops any query that runs longer than 900 seconds
  (`max_query_execution_time`).
- **Monthly compute limit.** Each workgroup is deactivated once it uses 240 RPU-hours in a month
  (`compute_limit_amount`), and once it uses 1 TB of cross-region data sharing. Everything on the
  workgroup counts, including the OrcaVault run.
