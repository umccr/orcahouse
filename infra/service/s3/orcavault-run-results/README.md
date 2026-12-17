# OrcaVault Run Results Bucket

The results buckets of [orcavault-run](../../../workload/orcavault-run/README.md), one per
environment: `orcavault-run-<env>-results-<account>-<region>-an`. Each run writes its event under
`runs/` (expires after 90 days) and dbt's run results and manifests under `v1/` and `state/`
(kept). What the run writes is specified in
[openspec/specs/orcavault-run](../../../../openspec/specs/orcavault-run/spec.md).

## Deploy

Apply before `orcavault-run`, which finds the bucket by name.

```
export AWS_PROFILE=unimelb-warehouse-prod-admin

terraform init
terraform plan
terraform apply
```

### One-off: adopting the buckets from orcavault-run

The buckets were first created by `orcavault-run` and moved here
([decision 0009](../../../../docs/decisions/0009-buckets-are-standalone-service-stacks.md)).
Neither step deletes or recreates a bucket.

1. Apply this stack. `imports.tf` imports both buckets and their settings; the plan must show
   only imports, no change, add or destroy.
2. Apply `orcavault-run` dev, then prod. The `removed` blocks in
   `modules/orcavault-run/s3.tf` drop the bucket from its state without destroying it; the plan
   must show only "will no longer be managed by Terraform", and no destroy.
3. Comment out `imports.tf` and the `removed` blocks, and check the plans show no changes.

Applied on 2026-12-17; both are kept commented out for the record.
