# Product

OrcaHouse — the UMCCR Enterprise Data Warehouse (EDW) project.

Reference architecture, glossary, and background docs live at https://github.com/umccr/orcahouse-doc. User stories live at https://github.com/umccr/orcahouse-user-stories. This repo (`README.md`) points to both.

## What OrcaHouse is

OrcaHouse is the data-warehouse program that captures, consolidates, history-tracks, and serves data from upstream **OrcaBus** — an event-driven estate of many small transactional microservice databases. The goal is business intelligence and an audit trail: capture change, consolidate it, observe it, archive it, and expose it for query and reporting.

**OrcaVault** is the first EDW under OrcaHouse. It serves the OrcaBus domain.

This repo holds the warehouse infrastructure (Terraform) under `infra/`, for the Redshift + data lake warehouse in the UniMelb warehouse account `115253169271`.

## Warehouse layering (vocabulary)

Use these terms verbatim; they come from `orcahouse-doc/glossary.md` and drive schema names:

- **Staging Area Layer**: ODS (Operational Data Store, read-only mounts of frontline DBs) and TSA (Transient Staging Area, non-RDBMS sources like spreadsheets/CSV).
- **Enterprise Data Warehouse Layer**: PSA (Persistent Staging Area) and DCL (Data Consolidation Layer). DCL applies Data Vault 2.0 — Raw Vault and Business Vault (HUB, LNK, SAT, EFFSAT, SAL).
- **Information Delivery Layer**: DM (Data Mart) and IM (Information Mart).

The dbt schemas are literally `psa`, `dcl`, `mart`. Standard DV2 columns: `LDTS` (load date timestamp), `RSRC` (record source), hash keys.

## Data flow

- OrcaBus Aurora → DMS CDC → S3 landing zone (Parquet) → Glue crawlers → Redshift Serverless (`orcavault` DB).
- The dbt project (dbt-redshift) lives in the **sibling `umccr/orcavault` repo**. This repo runs it daily (`infra/workload/orcavault-run`).
- Non-RDBMS sourcing (spreadsheets/CSV → TSA) lives in the **sibling `umccr/OrcaGlue` repo** (Pulumi + Glue).
- Marts are published back to S3 (Parquet) and shared cross-account via Lake Formation.

## Legacy PostgreSQL warehouse

The previous generation (Aurora PostgreSQL `orcahouse-db` in UMCCR prod account `472057503814`, the dbt-postgres project, the mart GraphQL API, the federated Athena catalog, the event-ingestion Lambdas) is no longer on `main`. It is maintained on the **`legacy-postgresql-warehouse`** branch while the Redshift warehouse takes over. It is still live: do not assume a legacy component is gone from production because it is gone from `main`.

## Downstream consumers

- **OrcaHouse UI** (`umccr/orcahouse-ui`): a static Next.js app at `https://portal.umccr.org/orcahouse/` (currently served by the legacy mart GraphQL API).
- **Athena**: warehouse-account workgroups (`infra/service/athena/workgroup`) for the lake path.
- **UMCCR prod account**: Lake Formation resource links to the shared marts (`infra/service/lakeformation/environments/umccr-prod`).

## Sibling repos (context, not in this repo)

- `umccr/orcavault` — the dbt-redshift project.
- `umccr/OrcaGlue` — Pulumi-deployed Glue ETL for TSA sourcing.
- `umccr/orcahouse-doc` — architecture, glossary, ERDs, generated dbt docs.
- `umccr/orcahouse-ui` — the consumer UI.
