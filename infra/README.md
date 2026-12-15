# infra

All Terraform, grouped by stack kind:

- [service/](service): one AWS service per stack, long-lived infrastructure or data.
- [workload/](workload): one data-flow outcome, spanning many services.
- [shared/](shared): capabilities that other stacks use, e.g. alerting.

Each directory with a `backend "s3"` block is an independent root: `cd` into it to run
`terraform`. The conventions, the catalog and how to add a stack are in
[docs/architecture/structure.md](../docs/architecture/structure.md).
