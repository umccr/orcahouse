Stack: [infra/workload/orcavault-run](../../infra/workload/orcavault-run/README.md)

# OrcaVault run: query the run results

Each run keeps dbt's `run_results.json` (and, for the build, `manifest.json`) in its results
bucket, at the `run_results_uri` and `run_manifests_uri` outputs:

```text
s3://<results bucket>/v1/run_results/year=<YYYY>/month=<MM>/day=<DD>/<execution name>/run_results.json
s3://<results bucket>/v1/manifest/year=<YYYY>/month=<MM>/day=<DD>/<execution name>/manifest.json
```

A run's manifest records the project as it ran, and can be downloaded as the
`--state` of a dbt command to compare against it.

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
