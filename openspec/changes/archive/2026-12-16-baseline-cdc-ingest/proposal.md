# Proposal

## Why

The OrcaBus databases reach the warehouse through three service stacks:
`vpc/endpoint-services/orcabus-db` (PrivateLink), `dms/orcabus-db` (CDC to the landing zone) and
`glue-crawler/orcabus-db` (Glue tables). The downstream half is already specified: orcavault's
[`cdc-watermark`](https://github.com/umccr/orcavault/tree/main/openspec/specs/cdc-watermark) and
[`cdc-deletes`](https://github.com/umccr/orcavault/tree/main/openspec/specs/cdc-deletes) specs
depend on what DMS writes (deletes were turned on in
[orcahouse-project#65](https://github.com/umccr/orcahouse-project/issues/65)). The upstream half
is not, so a DMS or crawler setting change could break orcavault with no spec delta in review.

This baseline records the current behaviour as the `cdc-ingest` spec. It is retrospective:
**no infrastructure changes**. The stacks were built in:

- [#232](https://github.com/umccr/orcahouse/pull/232): the VPC endpoint service
- [#234](https://github.com/umccr/orcahouse/pull/234), [#249](https://github.com/umccr/orcahouse/pull/249),
  [#257](https://github.com/umccr/orcahouse/pull/257): DMS CDC to Parquet, date partitions
- [#235](https://github.com/umccr/orcahouse/pull/235), [#266](https://github.com/umccr/orcahouse/pull/266):
  the Glue crawlers and their Lake Formation grants
- [#280](https://github.com/umccr/orcahouse/pull/280): the source heartbeat
- [#284](https://github.com/umccr/orcahouse/pull/284): deletes delivered
- [#292](https://github.com/umccr/orcahouse/pull/292): the case manager database, the first source
  added across every stack
- [#297](https://github.com/umccr/orcahouse/pull/297): the crawlers' schedule removed; the
  OrcaVault run starts them

Background: [orcahouse-project#88](https://github.com/umccr/orcahouse-project/issues/88).

## What Changes

- Adds the `cdc-ingest` spec, describing the behaviour on `main` today, including the wiring
  each replicated database needs across the stacks.
- Adds the runbook `docs/ops/cdc-ingest-add-source.md`: the PR #292 recipe, stacks and checks in
  dependency order, linked from each stack it touches.
- No Terraform change.

## Capabilities

### New Capabilities

- `cdc-ingest`: which OrcaBus databases are replicated, how they are reached, what lands in the
  landing zone and in what layout, the Glue databases and crawlers, and the wiring a replicated
  database needs in Lake Formation, the OrcaVault run and notification.

### Modified Capabilities

None. `orcavault-run` and `notification` are referenced, not changed.

## Impact

- Code: none. The behaviour lives in `infra/service/vpc/endpoint-services/orcabus-db`,
  `infra/service/dms/orcabus-db` and `infra/service/glue-crawler/orcabus-db`.
- Docs: the new runbook and links to it from the dms, glue-crawler, lakeformation,
  orcavault-run and notification READMEs; `docs/ops/README.md`.
- The landing zone bucket (`infra/service/s3/landing-zone`) is referenced as the DMS target, not
  owned ([decision 0009](../../../../docs/decisions/0009-buckets-are-standalone-service-stacks.md)).
- Later changes to the replicated databases, the output layout, deletes or the crawlers must
  modify this spec. Adding a source is a delta to its wiring requirement.
