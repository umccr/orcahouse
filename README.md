# OrcaHouse

<!-- Landing page only, capped at 60 lines by a pre-commit hook. Do not add content here: put a
     new how-to or note in its own docs/dev/<topic>.md and add one line to the Index in docs/README.md. -->

[![Pull Request Build Status](https://github.com/umccr/orcahouse/workflows/Pull%20Request%20Build/badge.svg)](https://github.com/umccr/orcahouse/actions/workflows/prbuild.yml)

Enterprise Data Warehouse Project

For user guide and project documentation, please refer to https://github.com/umccr/orcahouse-doc

For the Centre user stories tracking, please refer to https://github.com/umccr/orcahouse-project

This repo holds the Redshift + data lake warehouse. The legacy PostgreSQL warehouse (`orcahouse-db`, dbt-postgres, mart GraphQL API) is maintained on the [`legacy-postgresql-warehouse`](https://github.com/umccr/orcahouse/tree/legacy-postgresql-warehouse) branch.

## System Requirement

This is the monorepo for _long-serving_ infrastructure components of "the OrcaHouse" – the system.

Think of the OrcaHouse as "one single unit of warehouse" to deploy to an AWS account. The warehouse system components are then
breaking down into manageable units. Each unit represents as a directory structure underneath of [infra](infra) folder.

The [infra](infra) components are grouped by stack kind, see [infra/README.md](infra/README.md):

- [service](infra/service): one stack per "AWS service", owning long-lived infrastructure or data.
  _a.k.a. (AWS) Service-oriented Architecture (SOA)_
- [workload](infra/workload): purpose-built data flows that span many services, e.g. the daily OrcaVault run.
- [shared](infra/shared): cross-cutting capabilities that other stacks use, e.g. notification.

For example, If I am login the Warehouse account and looking into the Redshift service, I would expect any Redshift
resources being deployed showing up in Console UI would also be reflected in the [redshift](infra/service/redshift) component.

Similarly, If I am browsing at LakeFormation via Console UI, I would inspect the corresponding [lakeformation](infra/service/lakeformation) component terraform code.

The end-to-end data flow is in [docs/architecture](docs/architecture/README.md).

This enables parity between the Console UI and the Terraform code for one single unit deployment of the OrcaHouse.

Hence, one single unit deployment of the OrcaHouse deployment requires one AWS account. 

This is the system requirement for the warehouse.

## Documentation

See [docs/](docs/README.md) for setup, architecture, spec-driven changes and decision records.
