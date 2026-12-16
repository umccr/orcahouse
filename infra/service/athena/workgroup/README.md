# Athena workgroups

The Athena workgroups `development` and `production`, with their query results in the
`orcahouse-cache` buckets. The dbt-athena adapter needs them, and the OrcaVault run results are
queried in them. The default workgroup `primary` still works for ad hoc queries.

## Deploy

```
export AWS_PROFILE=unimelb-warehouse-prod-admin

terraform init
terraform plan
terraform apply
```
