# Project Structure

OrcaHouse holds the Terraform infrastructure of the Redshift + data lake warehouse (`infra/`). The legacy PostgreSQL warehouse lives on the `legacy-postgresql-warehouse` branch (see product.md).

## Top-level layout

```
orcahouse/
├── infra/            # Terraform stacks (see below)
├── Makefile          # Repo-wide: install / check / scan / baseline / test-runner / test-iac
├── .pre-commit-config.yaml
├── .secrets.baseline # detect-secrets baseline
└── README.md         # Points to orcahouse-doc and orcahouse-user-stories
```

## `infra/` — Terraform stacks

Each subdirectory is an independent Terraform root module with its own backend and lifecycle. **There is no top-level Terraform that applies them all.** You `cd` into a stack and run `terraform` there.

Stacks use **one directory per environment** (`environments/dev`, `environments/prod`) and **no Terraform workspaces**.

Stacks (grouped by purpose):

```
infra/
├── athena/
│   └── workgroup/            # Warehouse-account Athena workgroups (dev/prod) for the lake path
├── aurora/
│   ├── dba/                  # SQL scripts for the Data API backend database
│   ├── modules/aurora/
│   └── environments/
│       └── dev/ , prod/      # Warehouse-account Aurora "Data API backend" (consumer not yet wired)
├── dms/orcabus-db/           # DMS CDC: OrcaBus Aurora -> S3 landing zone (Parquet)
├── ec2/
│   ├── account-wide/         # Warehouse account-wide SG rule + EC2 Instance Connect Endpoint
│   └── warehouse-mgmt/       # Warehouse bastion (tunnel to Redshift)
├── glue-crawler/
│   ├── orcabus-db/           # Crawl CDC landing zone -> Glue DBs orcabus_<db>
│   └── orcavault-db/         # Crawl Redshift UNLOAD output -> Glue DB orcavault_<env>_mart
├── lakeformation/
│   └── environments/
│       ├── warehouse/        # LF producer: registered locations, internal + RAM cross-account grants
│       └── umccr-prod/       # LF consumer: resource links (mart, result)
├── notification/             # Failure alerts (Glue, crawlers, DMS, dbt runs) -> Slack via Amazon Q
├── orcavault-run/            # Daily run per env: CDC crawlers -> dbt run on ECS Fargate -> OrcaVaultRunFinished event
├── redshift/                 # Redshift Serverless (modules/redshift-serverless), environments dev/prod
├── s3/                       # Lake buckets: landing-zone, orcavault, oncovault, orcahouse-cache, pulumi-state
└── vpc/                      # endpoint-services (PrivateLink, IN USE), peer / transit-gateway / warehouse-vpc (NOT in use)
```

Notes on `infra/`:
- `infra/orcavault-run/docker/runner/` is a uv-managed Python project (the dbt runner image), tested by `make test-runner`.
- The PrivateLink stack `infra/vpc/endpoint-services/orcabus-db` is the connectivity actually in use between the warehouse account and the OrcaBus DB. `peer-main-vpc`, `transit-gateways`, and `warehouse-vpc` are present but **not deployed** (SCP-blocked or pivoted away from) — their READMEs say so. Do not revive them without confirming.

## `.agents/` and `.kiro/`

- `.agents/tasks/` holds research artifacts and task notes for agent work.
- `.kiro/steering/` holds these steering docs. Steering files can include other repo files by reference when extra context is needed.

## Conventions

- **Schema names are literal** (`psa`, `dcl`, `mart`, `tsa`, `ods`) and map to warehouse layers. Don't invent new schema names without a layering reason.
- **Terraform region is `ap-southeast-2` everywhere.** Standard default tags are `umccr-org:Product=OrcaHouse`, `umccr-org:Creator=Terraform`, `umccr-org:Service=OrcaHouse`, `umccr-org:Source=<repo url>`.
