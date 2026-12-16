# cdc-ingest Specification

## Purpose

Every change to the OrcaBus databases lands in the warehouse's landing zone as Parquet, inserts,
updates and deletes alike, and is catalogued as Glue tables that the OrcaVault run reads. Spans
`infra/service/vpc/endpoint-services/orcabus-db`, `infra/service/dms/orcabus-db` and
`infra/service/glue-crawler/orcabus-db`.

## Requirements

### Requirement: Replicated databases
The OrcaBus databases `case_manager`, `filemanager`, `metadata_manager`, `sequence_run_manager`
and `workflow_manager` SHALL be replicated, every table in their `public` schema. Replication
SHALL run once, in the warehouse account `115253169271`, and serve both the dev and prod
OrcaVault runs.

#### Scenario: New upstream table
- **WHEN** a new table is created in the `public` schema of a replicated database
- **THEN** its rows are replicated without any change here

### Requirement: The source is reached over PrivateLink
DMS SHALL reach the OrcaBus Aurora cluster `orcabus-db`, in the UMCCR prod account, through a VPC
endpoint service on an internal Network Load Balancer on port 5432, and an interface endpoint in
the warehouse account's `UomPrimaryVpc`. Only account `115253169271` SHALL be allowed to connect
to the endpoint service. Connections SHALL use TLS, with credentials from Secrets Manager
`orcahouse/dms/orcabus-db`.

#### Scenario: Another account
- **WHEN** an account other than `115253169271` requests an endpoint to the service
- **THEN** it is not allowed

### Requirement: Full load, then continuous CDC
Each database SHALL have its own replication task, `orcabus-db-task-<database>` (underscores as
hyphens), on the replication instance `orcabus-db-replication-instance`, that first loads every
table in full and then replicates changes continuously. Full-load rows SHALL carry an operation
and the task's start time as their commit time.

#### Scenario: Task started
- **WHEN** a replication task is started for a new database
- **THEN** each table is loaded in full, then its later changes follow

### Requirement: Inserts, updates and deletes are delivered
Every insert, update and delete SHALL be written as a row with its operation (`I`, `U` or `D`)
and its commit time in `_dms_cdc_timestamp`, in milliseconds. A delete row MAY carry only the
primary key. orcavault's `cdc-watermark` and `cdc-deletes` specs depend on this.

#### Scenario: Upstream delete
- **WHEN** a row is deleted upstream
- **THEN** a row with operation `D`, the row's primary key and the commit time lands in the landing zone

### Requirement: Output layout and format
Rows SHALL land in the landing zone bucket under
`orcabus/v1/cdc/<database>/<schema>/<table>/<YYYY>/<MM>/<DD>/`, partitioned by date, as Parquet
2.0 files compressed with GZIP. CDC files SHALL be written at least every hour, or sooner once a
file reaches 128 MB.

#### Scenario: A day's changes
- **WHEN** rows of `example_table` in `workflow_manager` change on 2026-01-02
- **THEN** they land under `orcabus/v1/cdc/workflow_manager/public/example_table/2026/01/02/`

### Requirement: The source keeps no unread WAL
Each source endpoint SHALL write a DMS heartbeat in the source's `public` schema every 5
minutes, so the source's replication slot advances even when a database has no changes.

#### Scenario: Quiet database
- **WHEN** a replicated database has no writes for a day
- **THEN** its replication slot still advances, and its write-ahead log does not grow

### Requirement: Glue databases and crawlers
Each replicated database SHALL have a Glue database `orcabus_<database>` and a crawler
`orcabus-db-crawler-<database>` (underscores as hyphens) over its folder in the landing zone,
with one Glue table per source table. Crawlers SHALL have no schedule; the OrcaVault run starts
them. Each crawl SHALL add only new folders.

#### Scenario: New day's partition
- **WHEN** the OrcaVault run starts a crawler after a day of CDC
- **THEN** the day's new partitions are added to the existing tables

### Requirement: Crawlers never drop tables
On a schema change, a crawler SHALL add new columns to the existing table, and SHALL log, not
apply, a column or table that disappears. The crawler's role SHALL have Lake Formation
`DESCRIBE` and `CREATE_TABLE` on its Glue database and `SELECT`, `ALTER` and `DROP` on its tables,
granted by the crawler stack.

#### Scenario: Upstream column dropped
- **WHEN** a column is dropped from an upstream table
- **THEN** the Glue table keeps the column, and the change is logged

### Requirement: Each replicated database is wired across the stacks
Each replicated database SHALL have, in dependency order: a DMS task (`dms/orcabus-db`); a
crawler and Glue database (`glue-crawler/orcabus-db`); Lake Formation grants on that database
(`lakeformation/environments/warehouse`); be in both OrcaVault runs' Glue databases and CDC
crawlers (`orcavault-run`); and have its task and crawler watched in prod (`notification`).

#### Scenario: Add a source
- **WHEN** a sixth OrcaBus database is added
- **THEN** each of those five stacks changes, in that order, as in `docs/ops/cdc-ingest-add-source.md`

#### Scenario: Missing from the run
- **WHEN** a database is replicated and crawled but not in the OrcaVault run's lists
- **THEN** the run neither crawls it nor can read it
