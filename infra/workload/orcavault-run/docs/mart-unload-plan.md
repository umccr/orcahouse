# The mart unload and the Aurora reload

After each build, the OrcaVault run unloads the mart from Redshift to S3, and
its run event starts OrcaGlue's `spreadsheet-mart-tables` job, which loads it
into the OrcaNexus Aurora database. See [The unload][unload] and OrcaGlue's
[Trigger][trigger].

## Flow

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

## Resources

| Resource                                                                           | Repository, path                   | Purpose                                                                                                                |
| ---------------------------------------------------------------------------------- | ---------------------------------- | ---------------------------------------------------------------------------------------------------------------------- |
| State machine `orcavault-run-<env>`                                                | orcahouse `infra/workload/orcavault-run`    | The flow above. Its `unload` sets the schema, S3 path and `glue_job_name`                                              |
| Role `orcavault-run-<env>-states-role`                                             | orcahouse `infra/workload/orcavault-run`    | Also `states:ListExecutions` on the state machine, and `glue:GetJobRuns` on the job                                    |
| Task `orcavault-run-<env>-dbt`                                                     | orcahouse `infra/workload/orcavault-run`    | The build, and with `ORCAVAULT_RUN_STEP=unload`, `dbt run-operation run_unload_schema`                                 |
| Procedure `public.unload_schema`                                                   | orcavault `macros/procedures/`     | Owned and deployed by hand by the PowerUser. Each deploy grants `EXECUTE` to `orcavault_builder`, the task users' role |
| Role `<env>-redshift-namespace-role`                                               | orcahouse `infra/service/redshift`         | UNLOADs with it. `unload_clean_arns` lets it delete under `v1/parquet/`, for `CLEANPATH`                               |
| Bucket `orcavault-<env>-warehouse-115253169271-ap-southeast-2-an`                  | orcahouse `infra/service/s3/orcavault`     | The unload's files, under `v1/`                                                                                        |
| Rule, workflow, `EVENT` trigger and job `orcaglue-<env>-spreadsheet-mart-tables-*` | orcaglue `spreadsheet-mart-tables` | Load Aurora after each run that unloaded                                                                               |

## Outcomes

The unload is in the run's event. A failed unload fails the execution, so the
Slack rules report it.

| dbt                                            | The unload                                                             | `outcome`                     | `unloadOutcome` |
| ---------------------------------------------- | ---------------------------------------------------------------------- | ----------------------------- | --------------- |
| `succeeded`, `warned`                          | succeeded                                                              | unchanged                     | `succeeded`     |
| `succeeded`, `warned`                          | failed or couldn't run, or the job ran too long or couldn't be checked | `failed` or `error`, with why | `failed`        |
| `failed`, `error`, `skipped`, or built nothing | not started                                                            | unchanged                     | `not_run`       |

## Decisions

| Question        | Decision                                                                                                                                              |
| --------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------- |
| Where it runs   | A second dbt task in the state machine, not a step a request can choose                                                                               |
| When            | After a `dbt` step that `succeeded` or `warned` and built something, so not after a test run                                                          |
| The procedure   | The PowerUser owns it and deploys it when it changes. The run only calls it                                                                           |
| Stale Parquet   | `CLEANPATH` deletes a table's earlier files first, so for a moment it has none. The CSV keeps `ALLOWOVERWRITE`, as the job reads it through manifests |
| Overlaps        | A run is skipped while an earlier one is going, and the unload waits while the job runs, so it doesn't replace files under an import                  |
| By hand         | The `unload_call` output in Query Editor v2, then the job                                                                                             |
| New mart tables | Reach Aurora only once they're in OrcaGlue's `job/mart_tables.json` and the OrcaNexus model                                                           |

## Deploy order

Dev first, then prod once the pull requests are approved. Both run orcavault
`648ee17` until prod has `tsa.redcap__case`.

1. `infra/service/redshift`, for the namespace role's delete. Before step 2, or every
   unload fails.
2. The procedure, from orcavault `fix/unload-schema-cleanpath`, in prod from its
   merge commit. In prod, before step 3, as the old one fails for the task user.
3. `infra/workload/orcavault-run`. Prod moves from the `d9af3f2` image to `648ee17`.
4. The orcaglue prod stack, with its rule off until a manual run passes.
5. Check a run: `unloadOutcome` is `succeeded`, a workflow run follows, and each
   table's Parquet files are from that unload.
6. Stop the hand unload and job in prod.

## Rollback

| What                 | How                                                        |
| -------------------- | ---------------------------------------------------------- |
| The unload           | Set the environment's `unload` to `null`, and apply        |
| The job's start      | `trigger-enabled: "false"`, and `pulumi up`                |
| `CLEANPATH`          | The owner deploys the `648ee17` procedure again            |
| The wait for the job | Remove the environment's `unload.glue_job_name`, and apply |

[unload]: ../README.md#the-unload
[trigger]:
  https://github.com/umccr/orcaglue/tree/main/spreadsheet-mart-tables#trigger
