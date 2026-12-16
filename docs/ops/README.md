# Operations

Runbooks and SOPs: procedures to run the warehouse that go beyond a few commands, or need a
manual or cross-account step. Short day-2 tasks stay in the stack's README.

One file per procedure, named `<prefix>-<task>.md`. The prefix is the stack id (its path under
`infra/<kind>/`, with `/` → `-`) for a one-stack procedure, or the capability name for one that
spans stacks. Each runbook's first line links to its stack, and the stack README's Operating
section links back.

## cdc-ingest

- [cdc-ingest-add-source.md](cdc-ingest-add-source.md): add an OrcaBus database to CDC, across
  dms, glue-crawler, lakeformation, orcavault-run and notification

## dms-orcabus-db

- [dms-orcabus-db-change-endpoint.md](dms-orcabus-db-change-endpoint.md): stop the tasks, apply
  an endpoint change, test the connections and resume

## ec2-warehouse-mgmt

- [ec2-warehouse-mgmt-connect.md](ec2-warehouse-mgmt-connect.md): reach Redshift and the other
  warehouse databases through the management host

## notification

- [notification-cross-account-topic-policy.md](notification-cross-account-topic-policy.md):
  ask the Slack topic owners to let the publisher roles publish

## orcavault-run

- [orcavault-run-initial-load.md](orcavault-run-initial-load.md): set up and load a new
  environment once
- [orcavault-run-release.md](orcavault-run-release.md): build, push and apply a new orcavault ref
- [orcavault-run-rerun-after-failure.md](orcavault-run-rerun-after-failure.md): run again once
  the cause of a failed run is fixed
- [orcavault-run-run-image-by-hand.md](orcavault-run-run-image-by-hand.md): run the image outside
  the state machine
- [orcavault-run-query-run-results.md](orcavault-run-query-run-results.md): query the dbt run
  results in Athena
