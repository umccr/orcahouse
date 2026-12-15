Stack: [infra/workload/orcavault-run](../../infra/workload/orcavault-run/README.md)

# OrcaVault run: run again after a failure

A failed run is not retried automatically, and the next daily run covers it. To
run it sooner, once the cause is fixed:

1. Start the same request again, which for a scheduled run is `{}`, with the
   `start_run_command` output or from the Step Functions console. dbt builds
   everything again, and the models skip the rows they already have. Start a new
   execution rather than a
   [redrive](https://docs.aws.amazon.com/step-functions/latest/dg/redrive-executions.html).
2. To rebuild only a part, such as the model that failed and what depends on it,
   select it: `{"args": "build --select <model>+"}`.
3. The run crawls the CDC again first, so a source that failed to load is crawled
   again too. To skip the crawl, add `"steps": ["dbt"]`.

If only the unload failed, i.e. the event's `unloadOutcome` is `failed`, the
models were still applied. Once it's fixed, unload by hand instead, see
[Operating](../../infra/workload/orcavault-run/README.md#operating).
