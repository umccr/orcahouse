# orcavault-run Specification

## Purpose

The OrcaVault dbt project is built on Redshift Serverless once a day in each environment, from
fresh CDC, and how each run went is published as one event that alerts and downstream jobs
react to. The mart is then unloaded to S3 for the mart crawler and OrcaGlue.

## Requirements

### Requirement: One run per environment
Each environment (`dev`, `prod`) SHALL have its own run, the Step Functions state machine
`orcavault-run-<env>` in account `115253169271`, which builds the `orcavault` database in the
workgroup `orcahouse-<env>`. Both environments SHALL run the same image from one ECR repository,
`orcavault-run-dbt`, tagged by the orcavault ref; each environment sets the ref it runs.

#### Scenario: Same ref in both environments
- **WHEN** dev and prod set the same `orcavault_release_ref`
- **THEN** both run the same image, and each builds in its own workgroup

### Requirement: Daily schedule
Each environment SHALL start a run every day at 03:00 `Australia/Melbourne` with the input
`{}`, after the OrcaGlue TSA jobs. The schedule SHALL retry starting the execution for up to
1 hour. Applying with `schedule_enabled = false` SHALL pause the schedule without removing the
run.

#### Scenario: Schedule paused
- **WHEN** an environment is applied with `schedule_enabled = false`
- **THEN** no daily run starts, and runs can still be started by hand

### Requirement: Requests
The execution input SHALL be a JSON object with optional `args` and `steps`. `args` SHALL be a
list of strings or a string split as a shell would, and SHALL start with `build`, `run`, `test`,
`seed` or `snapshot`; without it, the run is `dbt build`. Any other key, another command, or
`--target-path` or `--no-write-json` SHALL end the run with outcome `error`.

#### Scenario: Partial rebuild
- **WHEN** a run is started with `{"args": "build --select example_model+"}`
- **THEN** dbt builds `example_model` and its children only

#### Scenario: Unsupported command
- **WHEN** a run is started with `{"args": "docs generate"}`
- **THEN** it ends with outcome `error`, and the `error` names the supported commands

### Requirement: Steps
`steps` SHALL list the steps an execution does, from `crawl` and `dbt`; without it, both. Steps
SHALL run in that order whatever order is given. An unknown step SHALL fail the execution with
error `error`. An execution without `dbt` SHALL end without a run or event, and SHALL fail if a
crawl did not finish.

#### Scenario: Crawl only
- **WHEN** a run is started with `{"steps": ["crawl"]}` and every crawl finishes
- **THEN** the execution succeeds without running dbt or sending an event

#### Scenario: dbt only
- **WHEN** a run is started with `{"steps": ["dbt"]}`
- **THEN** no crawler is started, and the run event has an empty `crawlIncomplete`

### Requirement: The CDC is crawled before dbt
With the `crawl` step, the run SHALL start each `orcabus-db-crawler-<database>` crawler and wait
until each is ready, for up to 60 minutes from the execution's start. A crawler already running
SHALL be waited for, not started again. The run SHALL go on to dbt whether or not each crawl
finished, and SHALL report each that did not in `crawlIncomplete`.

#### Scenario: A crawl fails
- **WHEN** `orcabus-db-crawler-example` ends its crawl `FAILED`
- **THEN** dbt still runs, and the event's `crawlIncomplete` is `orcabus-db-crawler-example (failed)`

#### Scenario: Dev and prod at the same time
- **WHEN** the prod run starts a crawler that the dev run already started
- **THEN** the prod run waits for that crawl instead of failing to start it

### Requirement: Runs do not overlap
Before dbt, the run SHALL check for a running dbt task of its environment, including one started
by hand, and for an earlier running execution of its state machine. If either exists, the run
SHALL NOT start dbt, and SHALL end with outcome `skipped`.

#### Scenario: Earlier run still going
- **WHEN** a run starts while the previous day's run is still building
- **THEN** it ends `skipped` with an `error` saying an earlier run was still going, and the execution fails

### Requirement: Outcomes
Each run SHALL end with one outcome: `succeeded` (all built and passed), `warned` (only
warn-severity tests failed; models applied), `failed` (a model, seed or snapshot did not build,
an error-severity test or hook failed, or the unload failed), `error` (dbt or the unload could
not run, the request was invalid, or the run was stopped) or `skipped`.

#### Scenario: Warn-severity test fails
- **WHEN** every model builds and only a warn-severity test fails
- **THEN** the outcome is `warned`

### Requirement: The execution reflects the outcome
The execution SHALL succeed only when the outcome is `succeeded` or `warned`; its output SHALL
then be the run event's `detail`. Otherwise it SHALL fail with the outcome as its error, and the
event's `error`, or else its failed nodes, as its cause. A failed run SHALL NOT be retried; a
failure to start the task SHALL be retried.

#### Scenario: Run failed
- **WHEN** a model fails to build
- **THEN** the execution fails with error `failed`, and its cause lists the failed nodes

#### Scenario: No Fargate capacity
- **WHEN** the task cannot start for lack of capacity
- **THEN** starting it is retried, and the run is not counted as failed unless every retry fails

### Requirement: Runs time out
A dbt task SHALL be stopped after 4 hours, and an unload task after 30 minutes. A stopped task
SHALL give its run the outcome `error`, with `The run was stopped` or why in `error`.

#### Scenario: Run times out
- **WHEN** dbt is still running after 4 hours
- **THEN** its task is stopped, and the run event has outcome `error` and a null `logsUrl`

### Requirement: The run event is sent
Every execution with the `dbt` step SHALL end by sending one `OrcaVaultRunFinished` event,
source `orcahouse.orcavault`, to the account's default event bus, even if the runner wrote no
event. It SHALL NOT be sent for an execution that was stopped, or when Step Functions cannot
check for another run or send the event after retrying; those executions fail.

#### Scenario: Runner killed
- **WHEN** the dbt task is killed before the runner writes its event
- **THEN** the event is still sent, with outcome `error` and an `error` saying the runner wrote no event

### Requirement: Run event fields
The event's `detail` SHALL be flat, and SHALL always have every field: `environment`,
`outcome`, `error`, `runId`, `modelsSucceeded`, `modelsFailed`, `modelsSkipped`, `testsPassed`,
`testsWarned`, `testsFailed`, `failedNodes`, `warnedNodes`, `orcavaultRef`, `durationMinutes`,
`logsUrl`, `executionUrl`, `crawlIncomplete` and `unloadOutcome`. `error` SHALL be null unless
the outcome is `error`, `skipped` or a failed unload's.

#### Scenario: Succeeded run
- **WHEN** a run succeeds
- **THEN** its event has every field, `error` is null, `failedNodes` is empty and `unloadOutcome` is set

### Requirement: Run event text is safe to insert unescaped
`error`, `failedNodes`, `warnedNodes` and `crawlIncomplete` SHALL be single lines without double
quotes or backslashes, so a consumer can insert them into JSON unescaped. `failedNodes` and
`warnedNodes` SHALL list up to 10 node names, comma-separated, then `and <n> more`.
`crawlIncomplete` SHALL list `<crawler> (<reason>)` for each crawl that did not finish, comma
separated, or be empty.

#### Scenario: Many failed nodes
- **WHEN** 12 tests fail
- **THEN** `failedNodes` lists 10 names, then `and 2 more`

#### Scenario: Crawl reasons
- **WHEN** one crawl was still running and another could not be read
- **THEN** `crawlIncomplete` is `orcabus-db-crawler-a (still running), orcabus-db-crawler-b (not checked)`

### Requirement: The mart is unloaded after a build
In an environment with an unload configured, after a `dbt` step whose outcome is `succeeded` or
`warned` and that built at least one model, seed or snapshot, the run SHALL call orcavault's
`unload_schema` procedure for the `mart` schema to the environment's `orcavault` bucket under
`v1/`, as the task's database user. The schema, path and role SHALL come from the environment's
configuration, never from a request.

#### Scenario: Test-only run
- **WHEN** a run is started with `{"args": "test"}` and succeeds
- **THEN** no unload runs, and `unloadOutcome` is `not_run`

#### Scenario: Run failed
- **WHEN** dbt's outcome is `failed`
- **THEN** no unload runs, and `unloadOutcome` is `not_run`

### Requirement: The unload waits for the OrcaGlue job
Before unloading, the run SHALL wait while any run of the environment's
`orcaglue-<env>-spreadsheet-mart-tables-job` is starting, running, stopping or waiting, including
a run started by hand, for up to 60 minutes. If the job is still running then, or cannot be
checked, the run SHALL end with outcome `error` and SHALL NOT unload.

#### Scenario: Job still importing
- **WHEN** the OrcaGlue job is running when the build finishes, and finishes 10 minutes later
- **THEN** the unload starts after the job finishes

### Requirement: The unload outcome is reported
The event's `unloadOutcome` SHALL be `succeeded`, `failed`, or `not_run` when no unload ran. A
failed unload SHALL become the run's result: its `outcome`, `error` and `failedNodes` replace
dbt's, and `logsUrl` links to the unload task's logs. The models SHALL stay applied.

#### Scenario: Unload fails
- **WHEN** dbt succeeds and the unload fails
- **THEN** the event has outcome `failed`, `unloadOutcome` `failed`, and the unload's error and logs

### Requirement: The manifest is published
After every `dbt` step, the run SHALL write dbt's `manifest.json` to `state/manifest.json` in its
results bucket, `orcavault-run-<env>-results-<account>-<region>-an`, replacing the previous one.
It describes the models the environment builds, for the OrcaVault personal schemas.

#### Scenario: After a run
- **WHEN** a run's dbt step finishes and dbt wrote a manifest, with any outcome
- **THEN** `state/manifest.json` is that run's manifest

### Requirement: Run results are kept and queryable
After every dbt command, the run SHALL write dbt's `run_results.json` to its results bucket under
`v1/run_results/`, and after a `dbt` step also its `manifest.json` under `v1/manifest/`, partitioned
`year=<YYYY>/month=<MM>/day=<DD>/<run id>/`, and keep them. The run results SHALL be queryable
in Athena as `orcavault_run_<env>.run_results`, with partitions projected from the date.

#### Scenario: Query a day
- **WHEN** an analyst queries `orcavault_run_prod.run_results` for `year = '2026'`, `month = '01'`, `day = '02'`
- **THEN** they get one row per dbt command run that day, including each unload's

### Requirement: Run events expire
The runner's per-run event files under `runs/` in the results bucket SHALL expire after 90 days.
The dbt artifacts under `v1/` SHALL NOT expire.

#### Scenario: Old run
- **WHEN** a run is 100 days old
- **THEN** its `runs/<run id>/event.json` is gone, and its run results and manifest are still there

### Requirement: No recent success is alarmed
Each environment SHALL have the CloudWatch alarm `orcavault-run-<env>-no-recent-success`, in
`ALARM` when no execution of its state machine has succeeded in the last 30 hours, including
when no execution ran. Its name SHALL keep the `orcavault-run-<env>-` prefix, which
`notification` forwards to Slack.

#### Scenario: Schedule stopped
- **WHEN** no execution runs for 30 hours
- **THEN** the alarm enters `ALARM`, and the alert reaches `#alerts-<env>`

### Requirement: The task reads the CDC through Lake Formation
The run's task role SHALL have Lake Formation `DESCRIBE` on each Glue database it reads (the
`orcabus_<database>` CDC databases and `data_portal`) and `SELECT` and `DESCRIBE` on their
tables, granted by this stack.

#### Scenario: New CDC database
- **WHEN** a new `orcabus_<database>` is added to the run's databases and applied
- **THEN** the task can read its tables in the next run
