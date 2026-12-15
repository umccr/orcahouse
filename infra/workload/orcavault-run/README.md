# OrcaVault daily run

Builds the [umccr/orcavault](https://github.com/umccr/orcavault) dbt project on Redshift
Serverless once a day, in dev and prod: it crawls the CDC, runs dbt on ECS Fargate, unloads the
mart, and sends one `OrcaVaultRunFinished` event. Requests, steps, outcomes, the event, the
unload and the alarm are specified in
[openspec/specs/orcavault-run](../../../openspec/specs/orcavault-run/spec.md).

![orcavault-run.drawio.svg](orcavault-run.drawio.svg)

## Roots

| Directory | What it applies | Applied |
| --- | --- | --- |
| `account-wide` | The ECR repository `orcavault-run-dbt`, shared by both environments | once |
| `environments/dev`, `environments/prod` | The run: schedule, state machine, ECS task, roles, results bucket and Athena table, alarm. Each sets its ref in `release.auto.tfvars` | per environment |
| `modules/orcavault-run` | The module each environment uses; `terraform test` covers it | |
| `docker` | The image: orcavault at a ref, and the runner (`docker/runner`, a uv project; `make test-runner`) | built per release |

Each environment builds the `orcavault` database in its own workgroup, `orcahouse-<env>`. Its
outputs are under `orcavault_run`.

## Deploy

A deploy is a release: build and push the image for the environment's ref, then apply. See
[docs/ops/orcavault-run-release.md](../../../docs/ops/orcavault-run-release.md). Dev first,
then prod.

A new environment is set up and loaded once, before the daily schedule takes over:
[docs/ops/orcavault-run-initial-load.md](../../../docs/ops/orcavault-run-initial-load.md).

## Operating

Run the `terraform` commands in the environment's directory.

- **Start a run** with the `start_run_command` output, or from the Step Functions console with
  input `{}`. Leave the execution name to Step Functions.
- **Rebuild a part** with `{"args": "build --select <model>+"}`; skip the crawl with
  `"steps": ["dbt"]`; crawl only with `{"steps": ["crawl"]}`.
- **Run again after a failure**:
  [docs/ops/orcavault-run-rerun-after-failure.md](../../../docs/ops/orcavault-run-rerun-after-failure.md).
- **Unload the mart only** by running the `unload_call` output in Query Editor v2, connected to
  `orcavault` as the PowerUser, while no run or OrcaGlue job is going. Then start the
  [job](https://github.com/umccr/orcaglue/tree/main/spreadsheet-mart-tables#glue-job-run) by
  hand, as only a run's event starts it.
- **Add an OrcaBus database** (five stacks, this is step 4):
  [docs/ops/cdc-ingest-add-source.md](../../../docs/ops/cdc-ingest-add-source.md).
- **Turn the unload off** by setting the environment's `unload` to `null` and applying.
- **Pause the schedule** with `-var schedule_enabled=false`.
- **Stop a run** by stopping its task, from the ECS console or the execution's `RunDbt` or
  `RunUnload` step. The runner cancels dbt's queries, and the state machine still sends the run
  event. Stopping the execution instead also stops the task, but sends no event.
- **Read the logs** with the `logs_command` output, or the event's `logsUrl`.
- **Query the run results** in Athena:
  [docs/ops/orcavault-run-query-run-results.md](../../../docs/ops/orcavault-run-query-run-results.md).
- **Run a command the run doesn't support**, or debug the image:
  [docs/ops/orcavault-run-run-image-by-hand.md](../../../docs/ops/orcavault-run-run-image-by-hand.md).

## Limits

- **Workgroup limits.** The workgroup's query time and monthly compute limits apply to every
  run, see [infra/service/redshift](../../service/redshift/README.md#limits).
- **Image archiving.** An image that no environment has pulled for 90 days is archived, and
  deleted a year later, see `account-wide/main.tf`.
- **Overlapping runs.** A run started while a dbt task (even one from `debug_command`) or an
  earlier execution is going is `skipped`. Listing executions is eventually consistent, so two
  started within a second or so could both run.
- **The unload procedure isn't deployed by the run.** Its owner, the PowerUser, deploys it when
  orcavault's `macros/procedures/` changes (release step 4).
- **A dropped mart table's unload files stay**, as each unload only replaces the tables it
  unloads.
- **Network.** The task runs without a public IP. It needs to reach ECR and CloudWatch Logs to
  start, the `redshift-serverless` API for credentials, the workgroup on port 5439, and S3 for
  its event and artifacts, through VPC endpoints or a NAT gateway. `debug_command` checks it.
- **The diagram** doesn't show the CDC crawls or the unload yet.
- **Results bucket.** The results bucket is created in this stack, contrary to
  [decision 0009](../../../docs/decisions/0009-buckets-are-standalone-service-stacks.md); it is
  to be moved to `infra/service/s3/`.
