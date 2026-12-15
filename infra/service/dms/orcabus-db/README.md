# DMS CDC for orcabus-db

Change data capture from the OrcaBus Aurora PostgreSQL databases to the landing zone bucket, as
Parquet, with AWS DMS: one replication task per database, on one replication instance. The source
is reached over PrivateLink ([decision 0004](../../../../docs/decisions/0004-privatelink-to-orcabus-db.md)).
Background and solution references:
[orcahouse-project#88](https://github.com/umccr/orcahouse-project/issues/88).

```
Aurora PostgreSQL → DMS CDC → S3 landing zone (Parquet)
```

## Deploy

```
export AWS_PROFILE=unimelb-warehouse-prod-admin

terraform init
terraform plan
terraform apply
```

## Operating

- **Change an endpoint setting**: the tasks must be stopped first, see
  [docs/ops/dms-orcabus-db-change-endpoint.md](../../../../docs/ops/dms-orcabus-db-change-endpoint.md).
