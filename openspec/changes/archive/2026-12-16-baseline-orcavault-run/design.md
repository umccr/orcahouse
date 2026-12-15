# Design

## Context

This is a baseline. It records behaviour that is already on `main` (see proposal.md, Why). The
rationale below was recorded after the fact, from the stack README, the code comments and the
mart unload plan (`infra/workload/orcavault-run/docs/mart-unload-plan.md`, folded in here and
deleted).

- Affected roots: none change. The behaviour lives in `infra/workload/orcavault-run`
  (`account-wide`, `environments/dev`, `environments/prod`, `modules/orcavault-run`, and the
  runner in `docker/runner`).
- Environments: dev and prod, both in the warehouse account `115253169271`.
- `stacks.yaml`: no change. No state moves; no resource is replaced or destroyed.
- Downstream: `infra/shared/notification` (the run event and the alarm), OrcaGlue's
  `spreadsheet-mart-tables` job (started by the event; reads the unload's CSV),
  `infra/service/glue-crawler/orcavault-db` (crawls the unload's Parquet), the OrcaVault
  personal schemas (the manifest).
- Docs only: the stack README is restructured, its procedures move to `docs/ops/`, and its
  `docs/` folder is removed.

## Goals / Non-Goals

**Goals:**

- Capture the run's contract (requests, steps, outcomes, event, unload, artifacts, alarm) as
  testable requirements.
- Make the event's definition the spec, so `notification` and OrcaGlue depend on one place.

**Non-Goals:**

- Any change to the state machine, task, runner or schedule.
- Specifying orcavault's `unload_schema` procedure or the files it writes; orcavault owns them.
- The OrcaGlue side of the reload (its rule, workflow and job).

## Decisions

None of these meets the bar for a decision record; they are local to this stack.

- **Step Functions wraps dbt; dbt orders itself.** Within a run, dbt knows the model order. The
  state machine only schedules, checks for overlaps, runs the task and reports. The runner is a
  thin Python wrapper that checks the request and turns `run_results.json` into the event.
- **Fargate, not Lambda**, because a full build runs far longer than Lambda's time limit.
- **One image for both environments**, tagged by the orcavault ref, so dev and prod run the same
  build. ECR tags are immutable.
- **The crawl is inside the run and never blocks it.** A source whose crawl did not finish is
  read as of its last crawl, which only delays its data to a later run; the event reports it.
  Dev and prod read the same CDC, so a running crawl is waited for, not restarted.
- **No overlapping runs.** OrcaVault's incremental models assume runs do not overlap. Running
  tasks are counted as well as executions, because an execution has no task between its dbt and
  unload tasks, and a task started by hand counts too. Execution start times have whole
  seconds, so ties are broken by ARN.
- **No automatic retry of a failed run.** What failed would most likely fail again, and the next
  daily run covers it. Failures to start the task (throttling, no Fargate capacity) are retried.
- **`warned` succeeds.** Models were applied; only warn-severity tests failed.
- **One flat event with every field.** Consumers (EventBridge input transformers) need every
  placeholder set, and cannot escape text, so free-text fields are single lines without quotes
  or backslashes.

From the mart unload plan:

| Question        | Decision |
| --------------- | -------- |
| Where it runs   | A second run of the dbt task in the state machine, not a step a request can choose |
| When            | After a `dbt` step that `succeeded` or `warned` and built something, so not after a test run |
| The procedure   | The PowerUser owns it and deploys it when it changes. The run only calls it |
| Stale Parquet   | `CLEANPATH` deletes a table's earlier files first, so for a moment it has none. The CSV keeps `ALLOWOVERWRITE`, as the job reads it through manifests |
| Overlaps        | A run is skipped while an earlier one is going, and the unload waits while the job runs, so it does not replace files under an import, or send an event the job's busy workflow would drop |
| By hand         | The `unload_call` output in Query Editor v2, then the job |
| New mart tables | Reach Aurora only once they are in OrcaGlue's `job/mart_tables.json` and the OrcaNexus model |

The unload flow, as shipped:

```mermaid
flowchart LR
  build["crawl, skip if a run is going,<br/>dbt build"] --> should{"succeeded or warned,<br/>and built something?"}
  should -- no --> event
  should -- yes --> wait{"glue job<br/>running?"}
  wait -- "yes, recheck each minute" --> wait
  wait -- no --> unload["RunUnload<br/>CALL unload_schema"]
  unload --> parquet[("v1/parquet/mart/<br/>CLEANPATH")]
  unload --> csv[("v1/csv/mart/<br/>gzip, manifest")]
  unload --> event["OrcaVaultRunFinished"]
  parquet --> crawler["mart crawler"]
  event -- "unloadOutcome succeeded" --> glue["OrcaGlue rule → workflow → job"]
  csv --> glue
  glue --> aurora[("Aurora mart")]
```

The plan's deploy order (redshift namespace role → procedure → orcavault-run → OrcaGlue →
check a run → stop the hand unload) is done: prod's daily runs report `unloadOutcome`
`succeeded`, and the OrcaGlue job is started only by its event trigger (checked 2026-12-16).

## Risks / Trade-offs

- [Execution listing is eventually consistent] Two runs started within about a second could
  both run → accepted; the schedule starts one a day.
- [Monthly compute limit] Each workgroup is deactivated after 120 RPU-hours a month, and every
  run counts → listed under Limits in the stack README.
- [Query time limit] Queries over 900 seconds are stopped by the workgroup → listed under Limits.
- [Stale diagram] The diagram does not show the CDC crawl or the unload → noted in the README.
- [Results bucket inside the stack] Contrary to
  [decision 0009](../../../../docs/decisions/0009-buckets-are-standalone-service-stacks.md); to be
  moved to `infra/service/s3/` in a later refactor.

## Open Questions

None.
