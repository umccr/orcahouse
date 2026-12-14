# OrcaVault daily run

Builds the [umccr/orcavault](https://github.com/umccr/orcavault) dbt project on
Redshift Serverless once a day, in dev and prod. Each run crawls CDC first, see
[Crawling the CDC](#crawling-the-cdc), and unloads the mart after it builds, see
[The unload](#the-unload). An execution can be called with only partial steps,
see [Steps](#steps).

![orcavault-run.drawio.svg](docs/orcavault-run.drawio.svg)

## Environments

Dev and prod each have their own run, which builds the orcavault database in
their own workgroup, `orcahouse-dev` or `orcahouse-prod`. Both are in the
warehouse account, and resources created by an environment have the environment
name, to avoid conflicts.

| Directory                               | Purpose                                                                                                                     | Applied         |
| --------------------------------------- | --------------------------------------------------------------------------------------------------------------------------- | --------------- |
| `account-wide`                          | Creates the ECR repository, `orcavault-run-dbt`                                                                             | once            |
| `environments/dev`, `environments/prod` | The run infrastructure, with a schedule, state machine, task, roles, results and alarm                                      | per environment |
| `modules/orcavault-run`                 | The common module that each environment uses                                                                                |                 |
| `docker`                                | The python wrapper that performs `dbt build` and the unload                                                                 |                 |
| `docs`                                  | The [initial load](docs/initial-load.md) of a new environment, the [unload plan](docs/mart-unload-plan.md), and the diagram |                 |

There is a single image for both dev and prod to ensure that both use the same
build. The orcavault git ref controls which image is used for a deployment.

Within a single run, dbt orders itself, and knows how to apply models correctly.
So the Step Functions deployment represents an automation wrapper that can
schedule and orchestrate the run. The wrapper is a Python script that checks
inputs and returns well formatted outputs, which is primarily useful for
downstream notifications or services. Fargate is used as the executor for the
dbt run to avoid any time limits associated with a Lambda function, which would
be too short.

## Crawling the CDC

Each run starts by crawling the `infra/service/glue-crawler/orcabus-db` crawlers, so
that the CDC partitions are visible for dbt. One state machine in each
environment does this.

The run proceeds whether the crawls succeed or not. A source that didn't load is
stale, which only delays its data until a later run loads it. The run event's
`crawlIncomplete` lists each crawl that didn't finish,
`orcavault-run-crawl-incomplete` alerts a notification.

Step Functions can't wait for a crawl by itself, so each crawler is checked
until it's `READY`. A crawl still running after `crawl_max_wait_minutes`
proceeds in Glue, and the run builds without waiting. Dev and prod both read the
same CDC, so both runs start the same crawlers. Whichever starts second waits
for the crawl that is already running.

Only these upstream CDC crawlers are in the run with room to expand later either
upstream or downstream from the Step Function.

## The unload

After each `dbt` step that `succeeded` or `warned`, and built a model, seed or
snapshot, the run starts the task again to call orcavault's
[UNLOAD procedure](https://github.com/umccr/orcavault/blob/main/docs/dev/unload-schema.md)
with `dbt run-operation run_unload_schema`. It unloads each `mart` table to the
`unload_uri` output, as Parquet under `parquet/mart/<table>/` for the mart
crawler, and as gzipped CSV with a manifest under `csv/mart/<table>/` for
OrcaGlue's
[spreadsheet-mart-tables](https://github.com/umccr/orcaglue/tree/main/spreadsheet-mart-tables#trigger)
job, which loads the OrcaNexus Aurora database.

- **The run doesn't deploy the procedure.** Its owner, the PowerUser, does, see
  [Releasing a version](#releasing-a-version). Each deploy grants `EXECUTE` to
  `orcavault_builder`, the task user's role.
- **It isn't one of the [steps](#steps)**, so a request can't leave it out. To
  turn it off, set the environment's `unload` to `null` and apply.
- **Its arguments** come from the environment's `unload` variable, never from a
  request.
- **Its outcome** is the event's `unloadOutcome`, see
  [The run event](#the-run-event).
- **It replaces each table's Parquet files** with `CLEANPATH`, so the mart
  crawler never reads rows a table no longer has. For it, the namespace role can
  delete under `parquet/`, see `unload_clean_arns` in `infra/service/redshift`. The job
  reads the CSV through each table's manifest.
- **It waits while `unload.glue_job_name` runs**, even by hand, so it doesn't
  replace files the job is importing, or send an event that the job's busy
  workflow would drop. After `unload_max_wait_minutes`, or if the job can't be
  checked, the run ends with `error` without unloading.
- **A dropped table's files stay**, as each unload only replaces the tables it
  unloads.

## What a run does

Each run effectively runs `dbt build` which updates orcavault models. Tests are
run as part of this, with different kinds of outcomes representing success or
failure. OrcaVault's incremental models assume runs don't overlap, so the Step
Functions checks that no other executions are currently running. The run is
configured to start at 03:00 Melbourne time, which is after the OrcaGlue TSA
jobs (13:10 UTC), and crawls the CDC before it builds, see
[Crawling the CDC](#crawling-the-cdc).

### Outcomes

Each run ends with one of these outcomes, i.e. the `outcome` field of the event:

| Outcome     | Meaning                                                                                                               | Execution |
| ----------- | --------------------------------------------------------------------------------------------------------------------- | --------- |
| `succeeded` | Everything built and every test passed.                                                                               | succeeds  |
| `warned`    | Only warn-severity tests failed. Models were still applied.                                                           | succeeds  |
| `failed`    | A model didn't build, an error-severity test or a hook failed, or the unload failed.                                  | fails     |
| `error`     | dbt or the unload couldn't run, the request was invalid or selected nothing, or the run was stopped or never started. | fails     |
| `skipped`   | An earlier run, or a dbt task, was still going, so this one didn't start.                                             | fails     |

A succeeded execution's output is the event's `detail`. A failed execution has
no output. Its error is the outcome, and its cause is the event's `error`, or
else the failed nodes, so the Step Functions console shows what happened.

### When some models fail

If some models fail, the run is reported as failed, and everything that could
load does load.

- Models that succeeded stay loaded. Each model commits on its own.
- A failed model skips only the models that depend on it. Unrelated models still
  build, unless the run was started with `--fail-fast`, which you can request
  with `{"args": "build --fail-fast"}` as the execution's input, see
  [Requests](#requests).

A failed run is not retried automatically. Whatever failed would most likely
fail again, and the next daily run covers it. Once the cause is fixed, run it
again by hand, see
[Running again after a failure](#running-again-after-a-failure). Failures to
start the task, such as no Fargate capacity, are retried automatically.

## Initial load

A new environment is set up and loaded once, before the daily schedule takes
over. This creates the image repository, applies the environment, grants the
task's database user, and loads the legacy sources. This should always be
followed for a deployment in a new environment, see
[docs/initial-load.md](docs/initial-load.md).

## Operating

Each environment is run on its own. The `terraform` commands here are run in its
directory, `environments/dev` or `environments/prod`. Its outputs are under
`orcavault_run`.

- **Start a run** with the `start_run_command` output, or from the Step
  Functions console with input `{}`. Leave the execution name to Step Functions.
  Every run crawls the CDC first, which takes a few minutes, unless it's started
  with `{"steps": ["dbt"]}` only, and unloads the mart after it builds.
- **Crawl the CDC only** with `{"steps": ["crawl"]}`, see [Steps](#steps).
- **Unload the mart only** by running the `unload_call` output in Query Editor
  v2, connected to `orcavault` as the PowerUser, while no run or OrcaGlue job is
  going. Then start the
  [job](https://github.com/umccr/orcaglue/tree/main/spreadsheet-mart-tables#glue-job-run)
  by hand, as only a run's event starts it.
- **Pause the schedule** with `-var schedule_enabled=false`.
- **Stop a run** by stopping its task, from the ECS console or the execution's
  `RunDbt` or `RunUnload` step. The runner tells dbt to cancel its queries. If
  dbt hasn't exited in time ECS kills the task, and the state machine sends the
  run event. A run that reaches `run_timeout_hours` is stopped the same way.
  Stopping the execution instead also stops the task, but ends the execution
  before it sends the run event.
- **Logs can be read** with the `logs_command` output, or from the `logsUrl` in
  the run's event.
- **Release a new version** to dev, and then to prod, see
  [Releasing a version](#releasing-a-version).

### Releasing a version

`orcavault_release_ref` is the orcavault tag or commit that an environment runs.
Each environment sets it in its `release.auto.tfvars`. It's also the tag of the
image in ECR, and tags are immutable. Prefer to pin a release tag or commit.

A version is built once and then released to dev or prod. To do a release, run
the following steps:

1. Set the new ref in `environments/dev/release.auto.tfvars`. For example, this
   gets the latest commit on main:

   ```sh
   git ls-remote https://github.com/umccr/orcavault.git refs/heads/main | cut -f1
   ```

2. Build and push the image which takes the ref from the dev
   `release.auto.tfvars`:

   ```sh
   REF=$(sed -n 's/^orcavault_release_ref *= *"\([^"]*\)".*/\1/p' environments/dev/release.auto.tfvars)
   REPO=$(terraform -chdir=account-wide output -raw ecr_repository_url)
   aws ecr get-login-password | docker login --username AWS --password-stdin "${REPO%%/*}"
   docker buildx build --platform linux/arm64 --provenance=false --build-arg "ORCAVAULT_REF=$REF" -t "$REPO:$REF" --push docker/
   ```

   The image makes orcavault at that ref with the dbt version specified, and the
   runner from `docker/runner` with the versions in its `uv.lock`. The build
   runs `dbt deps` and `dbt parse`, so a ref that doesn't parse fails at the
   build step.

3. Apply using the published ref from `release.auto.tfvars`:

   ```sh
   terraform -chdir=environments/dev init
   terraform -chdir=environments/dev apply
   ```

4. If the ref changes orcavault's `macros/procedures/`, redeploy the procedure
   before the next run, as its owner, from orcavault at that ref:

   ```sh
   dbt run-operation deploy_unload_schema
   ```

   Or run the macro's `CREATE OR REPLACE PROCEDURE` and `GRANT` in Query Editor
   v2, connected to `orcavault` as a Federated user with the owner's role.

5. Apply steps 1 to 4 for the prod environment. The image is shared between prod
   and dev, so if the `release.auto.tfvars` ref is the same for both, you only
   need to build it once.

Commit each change to a `release.auto.tfvars`, so that the files consistently
document what each environment runs.

### Requests

The execution input is the dbt arguments for the run, and the steps it does. The
scheduled run's `{}` crawls the CDC, runs `dbt build`, and then unloads the
mart. Arguments can be specified in the input:

```json
{
  "args": [
    "build",
    "--select",
    "path:models/dcl/raw_vault/library+",
    "--vars",
    "{\"reread_from\": \"2026-09-01\"}"
  ]
}
```

`args` can also be a string, split as a shell would, such as
`{"args": "build --select +lims --full-refresh"}` or
`{"args": "build --selector orcabus"}`.

The command must be `build`, `run`, `test`, `seed` or `snapshot`. This runs the
Step Functions via ECS as the runner, tracks outcomes. Other commands can be run
manually, however this has no outcome tracking. See
[Running the image by hand](#running-the-image-by-hand). If you need to run
multiple commands, they should be executed in sequence with a new Step Functions
invocation.

### Steps

`steps` lists the steps an execution does. They're always done in the state
machine order, i.e. `crawl` then `dbt`, irrespective of the order defined here.
A `dbt` step that builds is followed by [the unload](#the-unload).

| `steps`       | Does                                                                            |
| ------------- | ------------------------------------------------------------------------------- |
| Not specified | `crawl`, then `dbt`                                                             |
| `["crawl"]`   | crawls the CDC, and ends without a run or event. Fails if a crawl didn't finish |
| `["dbt"]`     | runs dbt without crawling first, and sends the run event                        |

For example, `{"steps": ["dbt"], "args": "build --select lims+"}` rebuilds
`lims` and runs dbt without the crawler. A step that doesn't exist fails the
execution.

`steps` is only for the state machine. It gets removed before the runner gets a
request. Any other key is rejected by the runner. An execution without the `dbt`
step still counts as succeeded for the no-recent-success alarm.

### Running again after a failure

Once the cause is fixed, start the same request again, which for a scheduled run
is `{}`. dbt builds everything again, and the models skip the rows they already
have. To rebuild only a part, such as the model that failed and what depends on
it, select it using `{"args": "build --select lims+"}`. The run crawls the CDC
again first, so a source that failed to load is crawled again too. To skip the
crawl, add `"steps": ["dbt"]`, see [Steps](#steps).

If only the unload failed, i.e. `unloadOutcome` is `failed`, the models were
still applied, so once it's fixed, unload by hand, see [Operating](#operating).

Run again with a new execution rather than a
[redrive](https://docs.aws.amazon.com/step-functions/latest/dg/redrive-executions.html).

### The run event

Every execution with the `dbt` step ends by sending this event to the default
event bus, except one that was stopped, see [Operating](#operating), or one
where Step Functions couldn't check for another run or send the event, even
after retrying. Those fail the execution, which the no-recent-success alarm
reports. Notifications, and anything else that reacts to a run, should use the
event.

The runner writes how the run went to `runs/<execution name>/event.json` in the
results bucket. The state machine reads it, adds the fields every run event has,
and sends it to EventBridge. Even if the runner failed to write an event, the
state machine will properly format what gets sent to EventBridge with an `error`
field.

An example of an event going to EventBridge:

```json
{
  "source": "orcahouse.orcavault",
  "detail-type": "OrcaVaultRunFinished",
  "detail": {
    "environment": "prod",
    "outcome": "failed",
    "error": null,
    "runId": "4b8e1f3a-…",
    "modelsSucceeded": 140,
    "modelsFailed": 0,
    "modelsSkipped": 3,
    "testsPassed": 512,
    "testsWarned": 1,
    "testsFailed": 1,
    "failedNodes": "unique_hub_library_library_hk",
    "warnedNodes": "accepted_values_lims_type",
    "orcavaultRef": "v1.2.3",
    "durationMinutes": 42,
    "logsUrl": "https://ap-southeast-2.console.aws.amazon.com/cloudwatch/home?…",
    "executionUrl": "https://ap-southeast-2.console.aws.amazon.com/states/home?…",
    "crawlIncomplete": "",
    "unloadOutcome": "not_run"
  }
}
```

- The detail is flat, and every field is always there.
- `environment` is `dev` or `prod`.
- `error` says why the outcome is `error` or `skipped`, such as
  `The run was stopped`, and is null otherwise. Messages are formatted without
  quotes or backslashes to that an input transformer can put it in a JSON
  string.
- `failedNodes` and `warnedNodes` have up to 10 nodes.
- `durationMinutes` is from when the execution started.
- `logsUrl` is the task's log stream. It's null when the task never started, and
  when the run timed out. It's the unload task's when the unload didn't succeed.
- `crawlIncomplete` lists the crawls that didn't finish before dbt ran,
  separated by commas, such as `orcabus-db-crawler-filemanager (still running)`.
  Each is `not started`, `still running`, `failed`, `cancelled`, or
  `not checked` when its state couldn't be read. It's empty when every crawl
  finished, or the run had no `crawl` step.
- `unloadOutcome` is `succeeded`, `failed`, or `not_run` when dbt didn't succeed
  or warn, built nothing, such as a `test` run, or the environment has no
  unload. When it's `failed`, `outcome`, `error` and `failedNodes` are the
  unload's.

### The run's manifest

After every `dbt` step, the runner also writes dbt's `target/manifest.json` to
`state/manifest.json` in the results bucket based on the `manifest_uri`. It
describes the models the environment builds and where they are, and is replaced
by each run. This mechanism is what the OrcaVault personal schemas are based on,
see [README_DEV.md](https://github.com/umccr/orcavault/blob/main/README_DEV.md).
Each run's manifest is also kept with its run results, see
[The run's results](#the-runs-results).

### The run's results

After every run, the runner also writes dbt's `target/run_results.json` and
`target/manifest.json` to the results bucket, at the `run_results_uri` and
`run_manifests_uri`, with a Hive style partition by day:

```text
s3://<results bucket>/v1/run_results/year=<YYYY>/month=<MM>/day=<DD>/<execution name>/run_results.json
s3://<results bucket>/v1/manifest/year=<YYYY>/month=<MM>/day=<DD>/<execution name>/manifest.json
```

A run's manifest records the project as it ran, and can be downloaded as the
`--state` of a dbt command to compare against it. Athena reads every file under
a table's location, so each artifact has its own prefix.

The run results can be explored with Athena in the `run_results_table`, i.e.
`orcavault_run_<env>.run_results`, in the `development` or `production`
workgroup. Each row is one run's dbt command, or its unload's, whose
`args.which` is `run-operation` and whose file is under
`<execution name>/unload/`. It has the dbt fields:

| Column         | Contents                                                                                                                                                |
| -------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `metadata`     | The dbt version and `invocation_id`, and when it started. Its `env` has the run's `RUN_ID`, i.e. the execution name, `ORCAVAULT_REF` and `ENVIRONMENT`. |
| `results`      | One for each node or hook that ran, with its `status`, `message`, `execution_time` and `compiled_code`.                                                 |
| `elapsed_time` | The seconds the dbt command took.                                                                                                                       |
| `args`         | `which` and `invocation_command`, the dbt command that ran.                                                                                             |

The table doesn't need a crawler, because its partitions are projected from the
date. Filter on `year`, `month` and `day` to read fewer files. They're strings
with two digit months and days, such as `month = '01'`. The times are strings in
UTC, which `from_iso8601_timestamp` converts.
`cross join unnest(results) as t(r)` gives a row for each node or hook, with its
fields under `r`:

```sql
-- The runs this month, with how long they took.
select
  element_at(metadata.env, 'RUN_ID') as run_id,
  element_at(metadata.env, 'ORCAVAULT_REF') as orcavault_ref,
  from_iso8601_timestamp(metadata.invocation_started_at) as started_at,
  elapsed_time,
  args.invocation_command
from orcavault_run_prod.run_results
where year = '2026' and month = '11'
order by started_at desc;

-- The nodes that failed, errored or warned on a day.
select r.unique_id, r.status, r.message
from orcavault_run_prod.run_results
cross join unnest(results) as t(r)
where year = '2026' and month = '11' and day = '04'
  and r.status in ('error', 'fail', 'warn');

-- The slowest models,
select r.unique_id, avg(r.execution_time) as seconds, count(*) as runs
from orcavault_run_prod.run_results
cross join unnest(results) as t(r)
group by r.unique_id
order by seconds desc
limit 20;
```

The account uses Lake Formation and the grants are defined in
`infra/service/lakeformation/environments/warehouse`. That stack gives the PowerUser
read-only access to `orcavault_run_dev` and `orcavault_run_prod` and the Admin
full access. No other role is granted these databases.

### Running the image by hand

If you run the image manually, nothing will be recorded in the Step Functions
automation. This is what `debug_command` does. For example, locally, with AWS
credentials that can connect to Redshift:

```sh
docker run --rm -e AWS_PROFILE -v ~/.aws:/home/dbt/.aws:ro \
  -e ORCAVAULT_REDSHIFT_HOST=<workgroup endpoint> \
  -e ORCAVAULT_RUN_REQUEST='{"args": "test --select mart"}' \
  "$REPO:$REF"
```

Without `ORCAVAULT_RESULTS_BUCKET`, the event stays in the container, under
`ORCAVAULT_RESULTS_DIR`, and the manifest and run results aren't written. Only
the task definition sets `ENVIRONMENT` in the run results' `metadata.env`, so
it's missing when the image is run by hand.

To unload, set `ORCAVAULT_RUN_STEP=unload` and the variables in
[unload.py](docker/runner/orcavault_runner/unload.py).

### Local development

The runner uses [uv](https://docs.astral.sh/uv/getting-started/installation/)
for development. To run the tests:

```sh
cd docker/runner
uv run pytest
```

Its code is linted and formatted with ruff, which CI checks:

```sh
uv run ruff check --fix
uv run ruff format
```

The Terraform tests are the module:

```sh
cd modules/orcavault-run
terraform init -backend=false
terraform test
```

## Other considerations

- **Query time limit.** Each workgroup stops any query that runs longer than 900
  seconds (`max_query_execution_time`).
- **Monthly compute limit.** Each workgroup is deactivated once it uses 120
  RPU-hours in a month. Every run, and everything else on the workgroup, counts
  towards it, including this runner.
- **Image archiving.** An image that no environment has pulled for 90 days is
  archived, and deleted a year later, see `account-wide/main.tf`.
- **Overlapping runs.** A run is `skipped` while a dbt task runs, such as one
  started by `debug_command`, or an earlier execution is going, even one that
  only crawls. Two runs at once share their crawls, as a running crawler isn't
  started again, and the later one is skipped. Listing executions is eventually
  consistent, so two started within a second or so could both run.
- **The diagram** doesn't show the CDC crawls or the unload yet.
- **Network.** The task runs in the private subnets of `UomPrimaryVpc`, without
  a public IP. It needs to reach ECR and CloudWatch Logs to start, the
  `redshift-serverless` API to get credentials, the workgroup on port 5439, and
  S3 to write its event, manifest and run results. These need VPC endpoints or a
  NAT gateway. `debug_command` can be used to quickly check.
