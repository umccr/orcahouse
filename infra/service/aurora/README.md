# Aurora PostgreSQL (Data API backend)

An Aurora PostgreSQL cluster per environment, the backend database of the Data API. OrcaGlue's
`spreadsheet-mart-tables` job loads the OrcaVault mart into its `orcanexus` database. The cluster
can import from the `orcavault` bucket, and reads the mart through Aurora analytics (experimental).

## Roots

| Directory | What it applies |
| --- | --- |
| `environments/dev`, `environments/prod` | The cluster, its instance, parameter and subnet groups, and the S3 import and analytics roles |
| `modules/aurora` | The module each environment uses |
| `dba/` | SQL run by hand, not by Terraform (see Operating) |

## Deploy

```
export AWS_PROFILE=unimelb-warehouse-prod-admin

cd environments/<env>
terraform init
terraform plan
terraform apply
```

## Operating

- **Set up the database** once per environment, after the first apply: run `dba/*.sql` in
  order, as the master user. `00_init.sql` creates the `orcanexus` database; the rest run in it.
  Each file says what it does.

## Limits

- `dba/03_analytics.sql` is experimental.
