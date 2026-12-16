# DMS CDC for orcabus-db

Change data capture from the OrcaBus Aurora PostgreSQL databases to the landing zone bucket, as
Parquet, with AWS DMS: one replication task per database, on one replication instance. The source
is reached over PrivateLink ([decision 0004](../../../../docs/decisions/0004-privatelink-to-orcabus-db.md)).
Specified, with the crawlers and endpoint service, in
[openspec/specs/cdc-ingest](../../../../openspec/specs/cdc-ingest/spec.md). Background and solution references:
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
- **Add an OrcaBus database** (five stacks): [docs/ops/cdc-ingest-add-source.md](../../../../docs/ops/cdc-ingest-add-source.md).
