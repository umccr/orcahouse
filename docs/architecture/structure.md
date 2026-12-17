# Repo structure

How this repo is laid out, and where a new stack goes. Read it before adding or moving a stack.
For what the stacks do together, see the [architecture overview](README.md).

## The principle

One OrcaHouse is one unit of warehouse, deployed to one AWS account (the warehouse account
`115253169271`). It is broken into stacks, and each stack is one directory under `infra/`.

The code should mirror the AWS Console. If you look at Redshift in the console, the resources
you see are defined in [infra/service/redshift](../../infra/service/redshift). Lake Formation is
in [infra/service/lakeformation](../../infra/service/lakeformation), and so on.

Stacks are shaped in one of three ways, and each shape has its own home:

- **Service-oriented**: one stack is one AWS service's resources (S3, Redshift, Lake Formation,
  …). These live in `infra/service/`.
- **Workload-oriented**: one stack composes many services to deliver one data flow, e.g. the
  daily OrcaVault run. These live in `infra/workload/`.
- **Cross-cutting concern**: one stack provides a capability that other stacks use, e.g.
  failure notification. These live in `infra/shared/`.

## Top-level layout

```
.
├── README.md          # landing page (capped at 60 lines)
├── AGENTS.md          # rules for coding agents and the conventions they enforce
├── Makefile           # checks and tests, see docs/dev/README.md
├── stacks.yaml        # catalog: every Terraform root, listed once
├── check_catalog.py   # checks stacks.yaml against infra/ (make test-catalog)
├── infra/             # all Terraform, grouped by stack kind (below)
├── docs/              # architecture, dev how-tos, decisions; index in docs/README.md
├── openspec/          # spec-driven changes: specs/ (current behaviour), changes/ (in flight)
├── .github/workflows/ # PR build: pre-commit, test-catalog, test-runner, test-iac
└── .kiro/steering/    # pointers to AGENTS.md and docs/ only
```

## Kinds

Each directory under `infra/` is a stack **kind**. The kind is the only view the filesystem
shows. Every other view (by AWS service, by workload, by account, by environment) comes from
[stacks.yaml](../../stacks.yaml). Why: [decision 0006](../decisions/0006-infra-by-stack-kind.md).

| Kind | Holds | Named by |
|------|-------|----------|
| `infra/service/` | One stack provisions one AWS service, owns long-lived infrastructure or data, and knows nothing of the workloads that use it. | AWS service, then resource: `service/<aws-service>/<name>` |
| `infra/workload/` | Delivers one data-flow outcome. May span many services. | What it does: `workload/<purpose>` |
| `infra/shared/` | Provides a capability that other stacks use, e.g. alerting. | The concern: `shared/<concern>` |

## Where does my new stack go?

1. Does it provision one AWS service's long-lived resources (a bucket, a database, a crawler)
   and stay unaware of who uses them? Then it's **service**: `infra/service/<aws-service>/<name>/`.
   Add it beside an existing service directory if there is one.
2. Does it deliver one data-flow outcome by combining several services (schedule, compute,
   permissions, events)? Then it's **workload**: `infra/workload/<purpose>/`.
3. Does it provide something that other stacks consume, rather than produce data? Then it's
   **shared**: `infra/shared/<concern>/`.
4. Is it none of these? Don't force it. Discuss a new kind first (see "Adding a kind" below).

Search the existing stacks and modules before creating a new one.

## Anatomy of a stack

- A stack is one or more Terraform **roots**. A root is a directory with a `backend "s3"`
  block. Roots are independent: `cd` into one and run `terraform` there. There is no umbrella
  root.
- A single-environment stack is one root, e.g. `infra/service/dms/orcabus-db/`.
- A multi-environment stack uses `modules/` plus one root per environment:

  ```
  infra/service/redshift/
  ├── README.md
  ├── modules/<module>/
  └── environments/{dev,prod}/   # each a root, calling ../../modules/<module>
  ```

  Use one directory per environment, never a Terraform workspace
  ([decision 0003](../decisions/0003-environment-directories-no-workspaces.md)).
- Keep relative paths (module `source`, `file()`) inside the stack, so that the stack can move
  as a whole.
- Modules stay inside their stack, and are never shared across stacks. See
  [Writing Terraform modules](../dev/terraform-modules.md) and
  [decision 0007](../decisions/0007-terraform-modules-bounded-within-a-stack.md).
- Every stack has one `README.md`: what it provisions, how to deploy it, and any operational notes
  ([stack docs](../dev/stack-docs.md)).
- Terraform version, provider pin, backend settings and default tags are the same everywhere.
  See the Terraform rules in [AGENTS.md](../../AGENTS.md#terraform-rules).

## Current stacks

```
infra/
├── service/
│   ├── athena/workgroup/environments/{dev,prod}  # Athena workgroups for the lake path
│   ├── aurora/environments/{dev,prod}     # Aurora "Data API backend"
│   ├── dms/orcabus-db/                    # DMS CDC: OrcaBus Aurora -> S3 landing zone (Parquet)
│   ├── ec2/{account-wide,warehouse-mgmt}  # Account-wide SG rule + EICE, and the bastion
│   ├── glue-crawler/orcabus-db/           # Crawl the CDC landing zone -> Glue DBs orcabus_<db>
│   ├── glue-crawler/orcavault-db/         # Crawl the mart UNLOAD -> Glue DB orcavault_<env>_mart
│   ├── lakeformation/environments/        # warehouse (producer), umccr-prod (consumer)
│   ├── redshift/environments/{dev,prod}   # Redshift Serverless
│   ├── s3/                                # buckets, each environments/{dev,prod}; pulumi-state one root
│   └── vpc/                               # endpoint-services (PrivateLink, IN USE), others NOT in use
├── workload/
│   └── orcavault-run/                     # Daily run: crawl CDC -> dbt on ECS Fargate -> unload mart
└── shared/
    └── notification/                      # Failure alerts -> Slack via Amazon Q
```

[stacks.yaml](../../stacks.yaml) is the full list, root by root.

## Dependency order

Stacks are isolated by design and coupled by **names, not state**: no root reads another's
state. A stack finds what it needs by name, through a data source or a name written in its
config (a bucket, a role, a crawler, a Glue database). So the order below is not enforced by
Terraform; it is the order in which those names must exist.

1. **Buckets** (`s3/*`): deployed first and destroyed last
   ([decision 0009](../decisions/0009-buckets-are-standalone-service-stacks.md)).
2. **Network**: `vpc/endpoint-services/orcabus-db` (PrivateLink to the OrcaBus DB) and
   `ec2/account-wide`.
3. **Platform**: `redshift`, `aurora`, `athena/workgroup`, `ec2/warehouse-mgmt`, and the
   `lakeformation/environments/warehouse` admins and data lake locations.
4. **Ingest and catalog**: `dms/orcabus-db`, then `glue-crawler/orcabus-db`;
   `glue-crawler/orcavault-db`.
5. **Workload**: `orcavault-run` (`account-wide`, then its environments).
6. **Grants**: `lakeformation/environments/warehouse` grants on the Glue databases, then
   `lakeformation/environments/umccr-prod` (resource links to the shared databases).
7. **Shared**: `notification`, last in and first out: it watches resources by name and looks up
   the DMS ARNs.

`lakeformation/environments/warehouse` is one root in two places: its admins and locations come
before the stacks that grant themselves Lake Formation permissions (the crawlers,
`orcavault-run`), and its grants come after the databases those stacks create. A build from
empty would need it applied twice; this has not been tried.

```mermaid
flowchart LR
  subgraph buckets[Buckets]
    lz[s3/landing-zone]
    ov[s3/orcavault]
    cache[s3/orcahouse-cache]
    ovr[s3/orcavault-run-results]
  end
  eps[vpc/endpoint-services/orcabus-db]
  rs[redshift]
  dms[dms/orcabus-db]
  cdcc[glue-crawler/orcabus-db]
  martc[glue-crawler/orcavault-db]
  run[workload/orcavault-run]
  lf[lakeformation/warehouse]
  lfc[lakeformation/umccr-prod]
  notify[shared/notification]

  lz --> dms & cdcc & run
  ovr --> run
  eps --> dms
  dms --> cdcc
  ov --> martc & run & lf
  cache --> athena[athena/workgroup]
  ov --> aurora[aurora]
  rs --> run & lf
  cdcc --> run & lf & notify
  martc --> lf & notify
  run --> lf & notify
  dms --> notify
  lf --> lfc
```

An arrow means "must exist first": the target uses a name or ARN from the source. Stacks with
no arrows (`ec2/*`, `s3/oncovault`, `s3/pulumi-state`) can go in any order after their layer.

A change that spans stacks is one small change per stack, applied (ideally PR'd) in this order,
with a check between steps. Example: adding a CDC source in
[PR #292](https://github.com/umccr/orcahouse/pull/292) went `dms/orcabus-db` (verify the
Parquet lands) → `glue-crawler/orcabus-db` (verify the tables) → `lakeformation` (grant) →
`orcavault-run` (consume) → `notification` (watch). Tear down in reverse.

## Catalog

[stacks.yaml](../../stacks.yaml) lists every root once:

| Field | Meaning |
|-------|---------|
| `path` | Root directory from the repo root, e.g. `infra/service/athena/workgroup/environments/dev` |
| `kind` | `service`, `workload` or `shared`. It must match the directory under `infra/` |
| `workload` | Workload name (kind `workload` only) |
| `services` | AWS services the root provisions |
| `account` | AWS account the root deploys to |
| `env` | `dev`, `prod`, or `all` (one root serving both) |
| `state_key` | Only when the backend key breaks the convention below |

`make test-catalog` (also run in CI) runs [check_catalog.py](../../check_catalog.py). It checks
that every root is listed exactly once, that each `kind` matches its path, and that each backend
key follows the convention.

## State key convention

```
115253169271/orcahouse/<path under infra/>/terraform.tfstate
```

These keys live in the `terraform-states-363226301494-ap-southeast-2-an` bucket. The one
exception is `infra/service/lakeformation/environments/umccr-prod`, which keeps its state in the
UMCCR account's bucket `umccr-terraform-states`, under
`orcahouse/service/lakeformation/environments/umccr-prod/terraform.tfstate`. Its `state_key` is
recorded in the catalog.

The key follows the path, so moving a root means moving its state. See
[Move a stack](../dev/move-a-stack.md).

## Checklist: adding a stack

1. Pick the kind and the path (see "Where does my new stack go?").
2. Create the root(s), with the standard `terraform` block and the backend `key` from the
   convention.
3. Add one entry per root to [stacks.yaml](../../stacks.yaml).
4. Place it in the [dependency order](#dependency-order).
5. Write the stack's `README.md` ([template](../dev/stack-docs.md#readme-template)).
6. Run `terraform fmt -check && terraform validate && terraform plan` in each root, then
   `make check` and `make test-catalog`.

## Adding a kind

Rare, and it needs a reason. Add the directory under `infra/`, a row to the Kinds table above,
and the value to `KINDS` in [check_catalog.py](../../check_catalog.py). Record why in
[docs/decisions/](../decisions/README.md).
