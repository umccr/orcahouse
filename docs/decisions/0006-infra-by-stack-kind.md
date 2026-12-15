# 6. Group infra/ by stack kind, with a catalog

- Status: Proposed
- Date: 2026-12-15 (recorded after the fact; done 2026-12-14)

## Context

`infra/` was a flat list of stacks named by AWS service, mixed with purpose-built flows (the
daily OrcaVault run) and cross-cutting capabilities (alerting). A stack can be viewed by AWS
service, workload, account or environment, but a filesystem shows only one view. Recorded after
the fact, from [PR #303](https://github.com/umccr/orcahouse/pull/303).

## Decision

- Stacks sit under one **kind** directory: `service/` (one AWS service, long-lived),
  `workload/` (one data-flow outcome, may span services) and `shared/` (a capability that
  other stacks use). The rules are in [structure.md](../architecture/structure.md).
- Every other view comes from the catalog [stacks.yaml](../../stacks.yaml): one
  entry per root with `kind`, `services`, `account`, `env` and, for a workload, `workload`.
- Backend keys follow `115253169271/orcahouse/<path under infra/>/terraform.tfstate`.
  `make test-catalog` (in CI) checks the catalog and the keys.

All 27 roots had their state migrated, with a clean `plan` before and after.

## Consequences

- Where a stack goes, and what its state key is, follows from its kind and path.
- Moving a root means moving its state (steps in `docs/dev/move-a-stack.md`) and updating the catalog.
- Adding a kind means a directory, a row in `docs/architecture/structure.md`, and the value in
  `check_catalog.py`.
