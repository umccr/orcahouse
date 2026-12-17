# OrcaVault Run Results Bucket

The results buckets of [orcavault-run](../../../workload/orcavault-run/README.md), one per
environment: `orcavault-run-<env>-results-<account>-<region>-an`. Each run writes its event under
`runs/` (expires after 90 days) and dbt's run results and manifests under `v1/` and `state/`
(kept). What the run writes is specified in
[openspec/specs/orcavault-run](../../../../openspec/specs/orcavault-run/spec.md).

## Roots

One root per environment, `environments/dev` and `environments/prod`, each with its own state
([decision 0003](../../../../docs/decisions/0003-environment-directories-no-workspaces.md)).

## Deploy

Apply before `orcavault-run`, which finds the bucket by name. In the environment's directory, dev
first:

```
export AWS_PROFILE=unimelb-warehouse-prod-admin

cd environments/<env>
terraform init
terraform plan
terraform apply
```

The buckets were first created by `orcavault-run`. On 2026-12-17 they were moved here
([decision 0009](../../../../docs/decisions/0009-buckets-are-standalone-service-stacks.md)), then
split into one root per environment, both by import and `removed` blocks, with no bucket
recreated. Each environment's `imports.tf` keeps its imports commented out for the record.
