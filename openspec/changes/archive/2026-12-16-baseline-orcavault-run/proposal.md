# Proposal

## Why

`infra/workload/orcavault-run` builds the OrcaVault dbt project every day and is the warehouse's
main workload. Others consume what it promises: `infra/shared/notification` alerts on its run
event and alarm, OrcaGlue's `spreadsheet-mart-tables` job is started by the event and reads the
unload, and operators drive it through its requests and steps. That contract lives only in a
494-line README that also holds runbooks, rationale and a finished change plan.

This baseline records the current behaviour as the `orcavault-run` spec, so that later changes
modify the spec instead of the README. It is retrospective: **no infrastructure changes**. The
stack was built in:

- [#282](https://github.com/umccr/orcahouse/pull/282): the daily run on Step Functions and ECS
  Fargate, requests, outcomes, the run event and the no-recent-success alarm
- [#288](https://github.com/umccr/orcahouse/pull/288),
  [#289](https://github.com/umccr/orcahouse/pull/289): the legacy sources and the initial load
- [#291](https://github.com/umccr/orcahouse/pull/291): the run's manifest
- [#294](https://github.com/umccr/orcahouse/pull/294): the workgroup compute limits
- [#297](https://github.com/umccr/orcahouse/pull/297): crawling the CDC inside the run, steps
  and `crawlIncomplete`
- [#298](https://github.com/umccr/orcahouse/pull/298): the run results and their Athena table
- [#301](https://github.com/umccr/orcahouse/pull/301): the mart unload and the wait for the
  OrcaGlue job

It is the second stack on the [stack docs convention](../../../../docs/dev/stack-docs.md).

## What Changes

- Adds the `orcavault-run` spec, describing the behaviour on `main` today.
- Modifies the `notification` spec: the run-event requirement points to the `orcavault-run` spec
  for the event's fields, instead of the stack README.
- Restructures `infra/workload/orcavault-run/README.md` into Purpose, Roots, Deploy, Operating
  and Limits.
- Moves the procedures to `docs/ops/`: `orcavault-run-initial-load.md` (from
  `docs/initial-load.md`), `orcavault-run-release.md`, `orcavault-run-rerun-after-failure.md`,
  `orcavault-run-run-image-by-hand.md` and `orcavault-run-query-run-results.md`.
- Folds `docs/mart-unload-plan.md` into this change's design.md and deletes it: its deploy order
  shipped (prod unloads daily, and the OrcaGlue job is started only by the run event).
- Moves the diagram next to the README and removes the stack's `docs/` folder, and with it the
  `stack-docs-layout` hook's exclude for it.
- No Terraform or runner change.

## Capabilities

### New Capabilities

- `orcavault-run`: the daily run per environment: schedule, requests and steps, the CDC crawl,
  no overlapping runs, outcomes, the run event, the mart unload, the manifest and run results,
  and the no-recent-success alarm.

### Modified Capabilities

- `notification`: "OrcaVault run events are matched per environment" now names the
  `orcavault-run` spec as the definition of the event. No behaviour change.

## Impact

- Code: none. The behaviour lives in `infra/workload/orcavault-run/modules/orcavault-run/` and
  the runner in `docker/runner/`.
- Docs: the stack README, five new runbooks in `docs/ops/`, the removed stack `docs/` folder,
  the glue-crawler/orcabus-db README link, the pre-commit hook exclude.
- Consumers: `notification`, OrcaGlue's `spreadsheet-mart-tables` job (event and unload files),
  the OrcaVault personal schemas (the manifest). Later changes to any of these must modify this
  spec.
