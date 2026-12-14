# infra

Every directory with a `backend "s3"` block is an independent Terraform root, with its own
state and lifecycle. There is no umbrella root: `cd` into a stack and run `terraform` there.
For how the stacks fit together, see [docs/](../docs/README.md).

## Kinds

The filesystem shows one view, the stack **kind**. Every other view (by AWS service, by
workload, by account, by environment) comes from [stacks.yaml](stacks.yaml).

| Kind                     | Holds                                                                                                                                         | Named by          |
| ------------------------ | --------------------------------------------------------------------------------------------------------------------------------------------- | ----------------- |
| [service/](service)      | One stack provisions one AWS service (not an application microservice), owns long-lived infrastructure or data, and knows nothing of the workloads that use it. | AWS service       |
| [workload/](workload)    | Delivers one data-flow outcome. May span many services.                                                                                       | What it does      |
| [shared/](shared)        | Provides a capability that other stacks use, e.g. alerting.                                                                                   | The concern       |

Within any kind, a multi-environment stack uses `{modules,environments/<env>}`. There are no
Terraform workspaces.

To add a kind, add a directory here, its row above, and the value to `KINDS` in
[check_catalog.py](check_catalog.py).

## Stacks

```
infra/
├── service/
│   ├── athena/workgroup/                  # Athena workgroups (dev/prod) for the lake path
│   ├── aurora/environments/{dev,prod}     # Aurora "Data API backend"
│   ├── dms/orcabus-db/                    # DMS CDC: OrcaBus Aurora -> S3 landing zone (Parquet)
│   ├── ec2/{account-wide,warehouse-mgmt}  # Account-wide SG rule + EICE, and the bastion
│   ├── glue-crawler/orcabus-db/           # Crawl the CDC landing zone -> Glue DBs orcabus_<db>
│   ├── glue-crawler/orcavault-db/         # Crawl the mart UNLOAD -> Glue DB orcavault_<env>_mart
│   ├── lakeformation/environments/        # warehouse (producer), umccr-prod (consumer)
│   ├── redshift/environments/{dev,prod}   # Redshift Serverless
│   ├── s3/                                # landing-zone, orcavault, oncovault, orcahouse-cache, pulumi-state
│   └── vpc/                               # endpoint-services (PrivateLink, IN USE), others NOT in use
├── workload/
│   └── orcavault-run/                     # Daily run: crawl CDC -> dbt on ECS Fargate -> unload mart
└── shared/
    └── notification/                      # Failure alerts -> Slack via Amazon Q
```

## Catalog

[stacks.yaml](stacks.yaml) lists every root once, with its `kind`, `services`, `account`, `env`
and, for a workload, its `workload` name. When you add, move or remove a root, update it.
`make test-catalog` (also in CI) checks that every root is listed exactly once and that each
backend key follows the convention.

## State key convention

```
115253169271/orcahouse/<path under infra/>/terraform.tfstate
```

in the `terraform-states-363226301494-ap-southeast-2-an` bucket. The exception is
`service/lakeformation/environments/umccr-prod`, which keeps its state in the UMCCR account
bucket `umccr-terraform-states`, under `orcahouse/service/lakeformation/environments/umccr-prod/terraform.tfstate`.
Its `state_key` is recorded in the catalog.

Moving a root means moving its state. One root at a time:

1. `terraform plan` at the old location shows no changes.
2. `git mv` the root, update `key`, and `rm -rf .terraform/`.
3. `terraform init -migrate-state`, and answer `yes`.
4. `terraform plan` shows no changes.
