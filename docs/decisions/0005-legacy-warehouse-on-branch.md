# 5. Keep the legacy PostgreSQL warehouse on a branch

- Status: Proposed
- Date: 2026-12-15 (recorded after the fact; done 2026-12-14)

## Context

`main` held two warehouse generations side by side: the legacy PostgreSQL warehouse (Aurora
`orcahouse-db` in the UMCCR prod account, dbt-postgres, the mart GraphQL API, the federated
Athena catalog, event-ingestion Lambdas) and the Redshift + data lake warehouse that replaces
it. The legacy stack is still live and serves the OrcaHouse UI, so it could not be deleted.
Recorded after the fact, from [PR #302](https://github.com/umccr/orcahouse/pull/302).

## Decision

`main` holds only the Redshift + data lake warehouse. The legacy warehouse is maintained on the
[`legacy-postgresql-warehouse`](https://github.com/umccr/orcahouse/tree/legacy-postgresql-warehouse)
branch, cut from `cbcf369`. Every backend `key` was explicit, so removing directories did not
touch Terraform state, and nothing was applied.

## Consequences

- `main`, its docs and its agent context describe one system.
- A legacy fix is made on the branch, not on `main`.
- A legacy component missing from `main` may still run in production. Check the branch before
  assuming it is gone.
