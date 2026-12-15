# Glue crawlers for orcabus-db

One Glue crawler per OrcaBus database, `orcabus-db-crawler-<database>`, which crawls the CDC
that the [DMS CDC stack](../../dms/orcabus-db/README.md) writes to the landing zone into the Glue
database `orcabus_<database>`. Specified in
[openspec/specs/cdc-ingest](../../../../openspec/specs/cdc-ingest/spec.md).

## Deploy

```
export AWS_PROFILE=unimelb-warehouse-prod-admin

terraform init
terraform plan
terraform apply
```

## Operating

- **The crawlers have no schedule.** Each OrcaVault run starts them before it builds, in both
  dev and prod, see [infra/workload/orcavault-run](../../../workload/orcavault-run/README.md).
- **Crawl now** by starting a crawler from the console, or the OrcaVault run with
  `{"steps": ["crawl"]}`.
- **Add an OrcaBus database** (five stacks): [docs/ops/cdc-ingest-add-source.md](../../../../docs/ops/cdc-ingest-add-source.md).

## Limits

- Each crawl only crawls new folders, which adds the day's new partitions quickly.
