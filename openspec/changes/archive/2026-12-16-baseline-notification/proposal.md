# Proposal

## Why

The `infra/shared/notification` stack sends warehouse failures to Slack. Other stacks depend on
it without a written contract: `infra/workload/orcavault-run` sends the event its rules match and
names its alarms to suit them, and the DMS and crawler stacks must be added to its watch lists.
A change on either side could stop alerts with nothing in review to show it.

This baseline records the current behaviour as the `notification` spec, so that later changes
modify the spec instead of rewriting stack docs. It is retrospective: **no infrastructure
changes**. The stack was built in:

- [#274](https://github.com/umccr/orcahouse/pull/274): publisher role and SSM parameters
- [#278](https://github.com/umccr/orcahouse/pull/278): Glue job, crawler and DMS rules, and the
  dead-letter queue and its alarm
- [#283](https://github.com/umccr/orcahouse/pull/283): OrcaVault dbt run rules, incl. `warned`
- [#292](https://github.com/umccr/orcahouse/pull/292): the case manager DMS task and crawler
- [#297](https://github.com/umccr/orcahouse/pull/297): `crawl-incomplete` rule and forwarding of
  the `orcavault-run-<env>-*` alarms

It is also the pilot for one home per kind of stack doc: contract in the spec, runbooks in
`docs/ops/`, the stack README to a fixed set of sections.

## What Changes

- Adds the `notification` spec, describing the behaviour on `main` today.
- Restructures `infra/shared/notification/README.md` into Purpose, Roots, Deploy, Operating and
  Limits.
- Deletes `infra/shared/notification/ARCHITECTURE.md`: the rules move to the spec, the design
  notes to this change's design.md and the README's Limits.
- Moves `infra/shared/notification/CROSS_ACCOUNT_TOPIC_POLICY.md` to
  `docs/ops/notification-cross-account-topic-policy.md`, the first runbook in a new `docs/ops/`,
  with an index `docs/ops/README.md` and one line in the `docs/README.md` Index.
- No Terraform change.

## Capabilities

### New Capabilities

- `notification`: which warehouse failures reach Slack, per environment; rule naming and who may
  publish; the message format; delivery to the cross-account Slack topic, with a dead-letter
  queue and its alarm.

### Modified Capabilities

None.

## Impact

- Code: none. The behaviour lives in `infra/shared/notification/modules/` and
  `environments/{dev,prod}/main.tf`.
- Docs: the stack README, the two removed stack files, the new `docs/ops/`, the `docs/README.md`
  Index.
- Later changes to what is watched, the message format or delivery must modify this spec. A
  change to the `OrcaVaultRunFinished` event in `orcavault-run` must check it.
