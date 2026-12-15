# 9. Buckets are standalone service stacks, first in and last out

- Status: Proposed
- Date: 2026-12-16 (recorded after the fact)

## Context

The warehouse's data lives in S3: the CDC landing zone, the OrcaVault mart unload, the
OncoVault tables, the query cache. Its compute does not: DMS tasks, crawlers, Redshift, the
daily run. Compute is replaced, re-created and torn down far more often than the data, and
several stacks read the same bucket (the landing zone is read by DMS, the CDC crawlers and the
OrcaVault run; the OrcaVault bucket by the mart crawler, the run, Aurora and Lake Formation).

The warehouse data buckets were already built this way, in `infra/service/s3/*`, and every
consumer finds them by name. One bucket is not: `orcavault-run` creates its own results bucket
(run events and dbt artifacts). This record writes down why, reconstructed from the code.

## Decision

- Each bucket is its own service stack under `infra/service/s3/`, owning the bucket and its
  bucket-level settings.
- A stack that uses a bucket refers to it by name (a data source or a configured name). It never
  creates the bucket it consumes, and never reads the bucket stack's state.
- Buckets sit at the top of the [dependency order](../architecture/structure.md#dependency-order):
  deployed first, destroyed last.
- No capability owns a bucket. A spec that depends on one (e.g. DMS writing to the landing zone)
  references it as a dependency.

Alternative considered: create the bucket inside the stack that writes to it (e.g. the landing
zone inside `dms/orcabus-db`). Rejected: data outlives compute, destroying or moving a consumer
stack must not put the data at risk, and a bucket with several readers has no single natural
owner.

## Consequences

- `terraform destroy` on a compute stack cannot delete warehouse data.
- A new bucket is a separate stack and change, applied before the stacks that use it.
- Consumers depend on a bucket name, not on state; renaming a bucket is a cross-stack change in
  dependency order.
- Bucket stacks rarely change, so they rarely need a spec.
- The `orcavault-run` results bucket does not follow this yet. It is to be moved to
  `infra/service/s3/` in a later refactor. That moves the bucket from the `orcavault-run` state
  into a new stack's state, so it needs a maintainer's review first.
