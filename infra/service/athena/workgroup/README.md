# Athena workgroups

The Athena workgroups `development` and `production`, with their query results in the
`orcahouse-cache` buckets. The dbt-athena adapter needs them, and the OrcaVault run results are
queried in them. The default workgroup `primary` still works for ad hoc queries.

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
