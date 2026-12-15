# Design

## Context

This is a baseline. It records behaviour that is already on `main` (see proposal.md, Why). The
rationale below was recorded after the fact, from the code comments, the stack READMEs and the
PRs.

- Affected roots: none change. The behaviour lives in `infra/service/vpc/endpoint-services/orcabus-db`
  (two accounts: producer in UMCCR prod, consumer in the warehouse), `infra/service/dms/orcabus-db`
  and `infra/service/glue-crawler/orcabus-db`, all single roots.
- The landing zone bucket (`infra/service/s3/landing-zone`) is a dependency, not part of the
  capability ([decision 0009](../../../../docs/decisions/0009-buckets-are-standalone-service-stacks.md)).
- `stacks.yaml`: no change. No state moves; no resource is replaced or destroyed.
- Downstream: orcavault's `cdc-watermark` and `cdc-deletes` specs (what lands, deletes, commit
  time), `orcavault-run` (crawls, reads), `lakeformation`, `notification`.

## Goals / Non-Goals

**Goals:**

- Specify the upstream half of CDC, so a DMS or crawler change shows up as a spec delta.
- Make "add a source" a delta to one requirement, with a runbook.

**Non-Goals:**

- Any change to the stacks.
- The OrcaBus side beyond the endpoint service: logical replication on the source, the DMS user's
  grants upstream, and the secret's contents are set up outside this repo.
- Lake Formation grants as a whole; the `lakeformation` capability covers them.

## Decisions

- **The stacks stay separate service stacks.** No move to `workload/`, no state merge. PR #292
  showed the flow spans five stacks anyway (dms, crawler, lakeformation, orcavault-run,
  notification). Isolation keeps each step's blast radius small and lets a rollout stop between
  stacks: dms → verify the Parquet → crawler → verify the tables → grant → consume → watch.
  Merging dms and the crawler (and the endpoint service) was considered and rejected: it widens
  the blast radius onto the prod DMS task, removes the staged rollout, and needs two-account
  sessions for every apply.
- **PrivateLink, not peering or a transit gateway**:
  [decision 0004](../../../../docs/decisions/0004-privatelink-to-orcabus-db.md).
- **One task per database**, so a database can be stopped, reloaded or added on its own.
- **Deletes are delivered** (`cdc_inserts_and_updates = false`), so orcavault can end history
  instead of keeping deleted rows current (orcahouse-project#65).
- **Parquet, date-partitioned with slashes**, so Glue reads `YYYY/MM/DD` folders as partitions and
  each crawl only adds new folders.
- **Crawlers never drop**: a dropped upstream column or table is logged, not removed, so the
  warehouse keeps reading history.
- **No crawler schedule**: the OrcaVault run crawls just before it builds, so dbt reads the
  freshest partitions without a race between a schedule and the run (#297).

## Risks / Trade-offs

- [NLB target IP] The load balancer targets the Aurora cluster endpoint's IP as resolved at apply
  time. A failover or scaling event can change it, and DMS then cannot connect until the stack is
  applied again. A Lambda that keeps the target in sync was noted as a fix and not built.
- [One replication instance] `dms.t3.small`, single AZ, 20 GB: a failure stops every task;
  `notification` alerts on its `Failure` and `LowStorage` events.
- [LOB size] Large objects over 32 MB are truncated (limited LOB mode).
- [Wiring by hand] The database list is repeated in five stacks. A consistency check (like
  `test-catalog`) is an option if they drift; not built.

## Open Questions

None.
