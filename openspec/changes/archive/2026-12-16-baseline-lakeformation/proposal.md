# Proposal

## Why

`infra/service/lakeformation` decides who can read the warehouse's data lake tables, clinical
genomics metadata included: warehouse roles, Redshift, Aurora, and, through AWS RAM, the UMCCR
prod account. `AGENTS.md` treats Lake Formation grants as long-lived resources. Today a grant
change is a list edit in HCL with nothing that states the intended access.

This baseline records the current access as the `lakeformation` spec, so that every grant change
is a reviewable spec delta. It is retrospective: **no infrastructure changes**. The stack was
built in:

- [#253](https://github.com/umccr/orcahouse/pull/253): Lake Formation in the warehouse and the
  umccr-prod consumer
- [#261](https://github.com/umccr/orcahouse/pull/261), [#265](https://github.com/umccr/orcahouse/pull/265),
  [#269](https://github.com/umccr/orcahouse/pull/269): table sharing, setup trimmed to database
  and table grants
- [#286](https://github.com/umccr/orcahouse/pull/286): grants for the Aurora analytics roles
- [#292](https://github.com/umccr/orcahouse/pull/292): the case manager CDC database
- [#296](https://github.com/umccr/orcahouse/pull/296): the OrcaVault prod mart location and share
- [#298](https://github.com/umccr/orcahouse/pull/298): read access to the OrcaVault run results

## What Changes

- Adds the `lakeformation` spec, describing the access on `main` today.
- Links the spec from `infra/service/lakeformation/README.md`.
- No Terraform change.

## Capabilities

### New Capabilities

- `lakeformation`: Lake Formation only mode and its admins, the registered data lake locations,
  who in the warehouse account can read or change which Glue databases, what is shared with
  which consumer account, and the consumer side's resource links and grants.

### Modified Capabilities

None. Grants that a stack makes to its own role (the CDC crawlers in `cdc-ingest`, the OrcaVault
run's task in `orcavault-run`) stay in those specs.

## Impact

- Code: none. The behaviour lives in `infra/service/lakeformation/environments/warehouse`,
  `environments/umccr-prod` and `modules/lakeformation-consumer`.
- Access changes (a new role, database, consumer account or shared database) must modify this
  spec, and a maintainer should review them as a draft PR before apply, as they change
  cross-account access.
