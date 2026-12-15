Stack: [infra/workload/orcavault-run](../../infra/workload/orcavault-run/README.md)

# OrcaVault run: run the image by hand

Use this to run a dbt command the run doesn't support, or to debug the image.
Nothing is recorded in the Step Functions automation: there is no run event, no
outcome and no alert.

In the warehouse, the `debug_command` output runs the deployed task this way. A
running task started by hand makes a scheduled run `skipped`.

Locally, with AWS credentials that can connect to Redshift:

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
[unload.py](../../infra/workload/orcavault-run/docker/runner/orcavault_runner/unload.py).
