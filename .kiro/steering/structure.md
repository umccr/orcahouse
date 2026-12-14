# Project Structure

OrcaHouse holds the Terraform infrastructure of the Redshift + data lake warehouse (`infra/`). The legacy PostgreSQL warehouse lives on the `legacy-postgresql-warehouse` branch (see product.md).

## Top-level layout

```
orcahouse/
├── docs/             # Repo-level architecture overview and data-flow diagram
├── infra/            # Terraform stacks (see below)
├── Makefile          # Repo-wide: install / check / scan / baseline / test-catalog / test-runner / test-iac
├── .pre-commit-config.yaml
├── .secrets.baseline # detect-secrets baseline
└── README.md         # Points to orcahouse-doc and orcahouse-user-stories
```

## `infra/` — Terraform stacks

Stacks are grouped by **kind**: `infra/service/` (one AWS service per stack, long-lived), `infra/workload/` (purpose-built data flows), and `infra/shared/` (cross-cutting capabilities). See `infra/README.md` for the membership rules and the state key convention, and `infra/stacks.yaml` for the catalog of every root (checked by `make test-catalog`).

Each Terraform root is independent, with its own backend and lifecycle. **There is no top-level Terraform that applies them all.** You `cd` into a stack and run `terraform` there.

Stacks use **one directory per environment** (`environments/dev`, `environments/prod`) and **no Terraform workspaces**.

```
infra/
├── README.md                 # Kinds, membership rules, state key convention
├── stacks.yaml               # Catalog of every Terraform root
├── check_catalog.py          # make test-catalog
├── service/
│   ├── athena/workgroup/     # Warehouse-account Athena workgroups (dev/prod) for the lake path
│   ├── aurora/               # dba/, modules/aurora/, environments/{dev,prod}: Aurora "Data API backend" (consumer not yet wired)
│   ├── dms/orcabus-db/       # DMS CDC: OrcaBus Aurora -> S3 landing zone (Parquet)
│   ├── ec2/
│   │   ├── account-wide/     # Warehouse account-wide SG rule + EC2 Instance Connect Endpoint
│   │   └── warehouse-mgmt/   # Warehouse bastion (tunnel to Redshift)
│   ├── glue-crawler/
│   │   ├── orcabus-db/       # Crawl CDC landing zone -> Glue DBs orcabus_<db>
│   │   └── orcavault-db/     # Crawl Redshift UNLOAD output -> Glue DB orcavault_<env>_mart
│   ├── lakeformation/environments/
│   │   ├── warehouse/        # LF producer: registered locations, internal + RAM cross-account grants
│   │   └── umccr-prod/       # LF consumer: resource links (mart, result)
│   ├── redshift/             # Redshift Serverless (modules/redshift-serverless), environments dev/prod
│   ├── s3/                   # Lake buckets: landing-zone, orcavault, oncovault, orcahouse-cache, pulumi-state
│   └── vpc/                  # endpoint-services (PrivateLink, IN USE), peer / transit-gateway / warehouse-vpc (NOT in use)
├── workload/
│   └── orcavault-run/        # Daily run per env: CDC crawlers -> dbt run on ECS Fargate -> OrcaVaultRunFinished event
└── shared/
    └── notification/         # Failure alerts (Glue, crawlers, DMS, dbt runs) -> Slack via Amazon Q
```

Notes on `infra/`:
- `infra/workload/orcavault-run/docker/runner/` is a uv-managed Python project (the dbt runner image), tested by `make test-runner`.
- The PrivateLink stack `infra/service/vpc/endpoint-services/orcabus-db` is the connectivity actually in use between the warehouse account and the OrcaBus DB. `peer-main-vpc`, `transit-gateways`, and `warehouse-vpc` are present but **not deployed** (SCP-blocked or pivoted away from) — their READMEs say so. Do not revive them without confirming.

## `.agents/` and `.kiro/`

- `.agents/tasks/` holds research artifacts and task notes for agent work.
- `.kiro/steering/` holds these steering docs. Steering files can include other repo files by reference when extra context is needed.

## Conventions

- **Schema names are literal** (`psa`, `dcl`, `mart`, `tsa`, `ods`) and map to warehouse layers. Don't invent new schema names without a layering reason.
- **Terraform region is `ap-southeast-2` everywhere.** Standard default tags are `umccr-org:Product=OrcaHouse`, `umccr-org:Creator=Terraform`, `umccr-org:Service=OrcaHouse`, `umccr-org:Source=<repo url>`.
