# Lake Formation

Lake Formation in the warehouse account: its admins and data lake locations, the grants on the
Glue databases (CDC, mart and run results) to warehouse roles, and the cross-account sharing of
the mart to consumer accounts through AWS RAM. Each consumer account gets resource links to the
shared databases, and grants to its own roles. Who gets what is specified in
[openspec/specs/lakeformation](../../../openspec/specs/lakeformation/spec.md).

## Roots

| Directory | Account | Profile |
| --- | --- | --- |
| `environments/warehouse` | warehouse `115253169271` (producer) | `unimelb-warehouse-prod-admin` |
| `environments/umccr-prod` | UMCCR prod (consumer) | `umccr-prod-admin` |
| `modules/lakeformation-consumer` | used by consumer roots | |

## Deploy

Apply `environments/warehouse` first, then the consumer:

```
export AWS_PROFILE=<profile>

cd environments/<env>
terraform init
terraform plan
terraform apply
```

## Operating

- **Add an OrcaBus database** (five stacks, this is step 3):
  [docs/ops/cdc-ingest-add-source.md](../../../docs/ops/cdc-ingest-add-source.md).

## Limits

- **Lake Formation only mode.** In the warehouse account, access to data lake tables is
  controlled by Lake Formation grants, not S3 bucket or IAM policies alone. A role needs a grant
  here (or in the stack that owns it) to read a table. See
  [how Lake Formation works](https://docs.aws.amazon.com/lake-formation/latest/dg/how-it-works.html).
- **Order with other stacks.** The admins and locations must exist before stacks that grant
  themselves permissions, and the grants need the Glue databases those stacks create; see the
  [dependency order](../../../docs/architecture/structure.md#dependency-order).
