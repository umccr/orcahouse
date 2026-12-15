# Architecture overview

OrcaHouse is the UMCCR Enterprise Data Warehouse (EDW) program. It captures, consolidates,
history-tracks and serves data from upstream **OrcaBus**, an event-driven estate of many small
transactional microservice databases, for business intelligence and an audit trail.
**OrcaVault** is the first EDW under OrcaHouse and serves the OrcaBus domain.

This repo holds the infrastructure (Terraform) of the Redshift + data lake warehouse in the
UniMelb warehouse account `115253169271`, region `ap-southeast-2`. For the system design,
glossary and user guide, see [orcahouse-doc](https://github.com/umccr/orcahouse-doc).

Issues: https://github.com/umccr/orcahouse-project/issues

## Scope and boundaries

- OrcaHouse owns the warehouse account's long-lived infrastructure: CDC ingest, the lake
  buckets, Glue catalogs, Redshift, Lake Formation sharing, the bastion, alerting, and the daily
  OrcaVault run. The stack layout is in [infra/README.md](../../infra/README.md).
- It does not own the data models or the TSA loads. It runs them and provides their infrastructure.

| Direction  | Repo / system | Interface |
|------------|---------------|-----------|
| Upstream   | OrcaBus Aurora (UMCCR prod account) | PrivateLink endpoint service, DMS CDC |
| Sibling    | [umccr/orcavault](https://github.com/umccr/orcavault): the dbt-redshift project | Run daily by `workload/orcavault-run` |
| Sibling    | [umccr/orcaglue](https://github.com/umccr/orcaglue): Glue ETL for TSA (spreadsheets, CSV) | Pulumi state in `service/s3/pulumi-state`; reads the mart CSV UNLOAD |
| Sibling    | [umccr/oncovault](https://github.com/umccr/oncovault) | Lake bucket `service/s3/oncovault` |
| Downstream | [umccr/orcahouse-ui](https://github.com/umccr/orcahouse-ui), at `portal.umccr.org/orcahouse/` | Still served by the legacy mart GraphQL API |
| Downstream | Athena users | Warehouse-account workgroups, `service/athena/workgroup` |
| Downstream | UMCCR prod account | Lake Formation resource links to the shared marts |
| Downstream | Event consumers | `OrcaVaultRunFinished` on EventBridge |
| Docs       | [umccr/orcahouse-doc](https://github.com/umccr/orcahouse-doc) | Architecture, glossary, ERDs, dbt docs |

## Data flow

```
 UMCCR prod account                    Warehouse account 115253169271
┌──────────────────┐   PrivateLink   ┌──────────────────────────────────────────────────────────┐
│ OrcaBus Aurora   │────────────────▶│ service/dms/orcabus-db                                   │
│                  │  service/vpc/   │   CDC as Parquet ──▶ service/s3/landing-zone             │
│                  │  endpoint-      │                                │                         │
│                  │  services/      │ service/glue-crawler/orcabus-db ▼                        │
│                  │  orcabus-db     │   Glue DBs orcabus_<db>                                  │
│                  │                 │                                │                         │
│                  │                 │ workload/orcavault-run (daily, per env)                  │
│                  │                 │   1. start the CDC crawlers, wait                        │
│                  │                 │   2. dbt build on ECS Fargate ──▶ service/redshift       │
│                  │                 │      (umccr/orcavault)            orcavault DB           │
│                  │                 │   3. UNLOAD mart ──▶ service/s3/orcavault                │
│                  │                 │        parquet/ ─▶ service/glue-crawler/orcavault-db     │
│                  │                 │                     Glue DB orcavault_<env>_mart         │
│                  │                 │        csv/     ─▶ OrcaGlue spreadsheet-mart-tables     │
│                  │                 │   4. OrcaVaultRunFinished event                          │
│                  │  LF resource    │                                                          │
│ service/lake-    │◀────links───────│ service/lakeformation/environments/warehouse (RAM grants)│
│ formation/envs/  │                 │                                                          │
│ umccr-prod       │                 │ shared/notification: failures ──▶ Slack (Amazon Q)       │
└──────────────────┘                 └──────────────────────────────────────────────────────────┘
```

- The daily run, per environment at 03:00 Australia/Melbourne: one state machine starts the
  `orcabus-db` CDC crawlers (which have no schedules of their own), runs dbt, unloads the marts
  and sends `OrcaVaultRunFinished`.
- Non-RDBMS sources (spreadsheets, CSV → TSA) are loaded by OrcaGlue.
- Redshift is reached through the bastion, `service/ec2/warehouse-mgmt`.
- Each step has its own README with the details, e.g.
  [workload/orcavault-run](../../infra/workload/orcavault-run/README.md).

## Platform

- Terraform only. Each stack is an independent root with its own S3 state; there is no umbrella
  root. Stacks are grouped by kind ([decision 0006](../decisions/0006-infra-by-stack-kind.md)),
  with one directory per environment ([decision 0003](../decisions/0003-environment-directories-no-workspaces.md)).
- Network: the existing `UomPrimaryVpc`. The OrcaBus DB is reached over PrivateLink
  ([decision 0004](../decisions/0004-privatelink-to-orcabus-db.md)). No database endpoint is public.
- Human access is via IAM Identity Center SSO roles. Deploying needs an admin session.

## Warehouse layering (vocabulary)

These terms come from the orcahouse-doc glossary and drive the schema names:

- **Staging Area Layer**: ODS (Operational Data Store, read-only mounts of frontline DBs) and
  TSA (Transient Staging Area, non-RDBMS sources such as spreadsheets/CSV).
- **Enterprise Data Warehouse Layer**: PSA (Persistent Staging Area) and DCL (Data
  Consolidation Layer). DCL applies Data Vault 2.0: Raw Vault and Business Vault (HUB, LNK,
  SAT, EFFSAT, SAL).
- **Information Delivery Layer**: DM (Data Mart) and IM (Information Mart).

The schema names are literal (`psa`, `dcl`, `mart`, `tsa`, `ods`). Do not invent new ones
without a layering reason.

## Legacy PostgreSQL warehouse

The previous generation is no longer on `main`. That covers the Aurora PostgreSQL `orcahouse-db`
in UMCCR prod account `472057503814`, the dbt-postgres project, the mart GraphQL API, the
federated Athena catalog and the event-ingestion Lambdas. They are maintained on the
[`legacy-postgresql-warehouse`](https://github.com/umccr/orcahouse/tree/legacy-postgresql-warehouse)
branch and are **still live** ([decision 0005](../decisions/0005-legacy-warehouse-on-branch.md)).
