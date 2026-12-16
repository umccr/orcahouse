Stacks: [dms/orcabus-db](../../infra/service/dms/orcabus-db/README.md),
[glue-crawler/orcabus-db](../../infra/service/glue-crawler/orcabus-db/README.md),
[lakeformation](../../infra/service/lakeformation/README.md),
[orcavault-run](../../infra/workload/orcavault-run/README.md),
[notification](../../infra/shared/notification/README.md)

# CDC ingest: add an OrcaBus database

Adds a database to CDC, from DMS to the alerts. It touches five stacks, one small change each,
applied in [dependency order](../architecture/structure.md#dependency-order) with a check between
steps. [PR #292](https://github.com/umccr/orcahouse/pull/292) (the case manager database) is the
worked example. The contract is the `cdc-ingest` spec (`openspec/specs/cdc-ingest/spec.md`):
specify the change as a delta to its "wired across the stacks" requirement.

Below, `<db>` is the database name with underscores (e.g. `example_manager`) and `<db-name>` the
same with hyphens (`example-manager`).

## Before you start

- On the OrcaBus side, outside this repo: the database has logical replication, and the DMS user
  in `orcahouse/dms/orcabus-db` can read it. Agree this with the OrcaBus team.
- An admin SSO session for the warehouse account. Plan each step; a maintainer applies.

## 1. DMS: `infra/service/dms/orcabus-db`

Add `<db>` to `local.databases` in `main.tf`. The plan adds a source endpoint, an S3 target
endpoint and the task `orcabus-db-task-<db-name>`, and changes nothing else. Apply.

Check: the task is running, its full load finishes, and Parquet appears under
`orcabus/v1/cdc/<db>/public/` in the landing zone.

## 2. Crawler: `infra/service/glue-crawler/orcabus-db`

Add `<db>` to `local.databases` in `main.tf`. The plan adds the Glue database `orcabus_<db>`, the
crawler `orcabus-db-crawler-<db-name>` and its Lake Formation grants. Apply.

Check: start the crawler once from the console; the tables appear in `orcabus_<db>`.

## 3. Lake Formation: `infra/service/lakeformation/environments/warehouse`

Add `orcabus_<db>` to `local.databases` in `permissions_warehouse.tf`. The plan adds grants for the
PowerUser, the admins and the Redshift namespace roles. Apply.

Check: the PowerUser can query a table of `orcabus_<db>` in Athena.

## 4. OrcaVault run: `infra/workload/orcavault-run`

In both `environments/dev/main.tf` and `environments/prod/main.tf`, add `orcabus_<db>` to
`glue_databases` and `orcabus-db-crawler-<db-name>` to `cdc_crawler_names`. Apply dev, then prod.

Check: the next run's event has an empty `crawlIncomplete`, and the task can read the new tables
(models that use them are an orcavault change).

## 5. Notification: `infra/shared/notification/environments/prod`

Add `orcabus-db-task-<db-name>` to `dms_replication_task_ids` and `orcabus-db-crawler-<db-name>`
to `crawler_names`. The plan adds the rule `orcahouse-notify-prod-dms-orcabus-db-task-<db-name>`
and updates the crawler rules. Apply.

## Removing a database

Reverse order: notification, orcavault-run, Lake Formation, crawler, then DMS. Removing the
crawler's Glue database drops its tables; the Parquet in the landing zone stays.
