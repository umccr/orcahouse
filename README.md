# OrcaHouse

<!-- Landing page only, capped at 60 lines by a pre-commit hook. Do not add content here: put a
     new how-to or note in its own docs/dev/<topic>.md and add one line to the Index in docs/README.md. -->

[![Pull Request Build Status](https://github.com/umccr/orcahouse/workflows/Pull%20Request%20Build/badge.svg)](https://github.com/umccr/orcahouse/actions/workflows/prbuild.yml)

Enterprise Data Warehouse Project

For user guide and project documentation, please refer to https://github.com/umccr/orcahouse-doc

For the Centre user stories tracking, please refer to https://github.com/umccr/orcahouse-project

This repo holds the Redshift + data lake warehouse. The legacy PostgreSQL warehouse (`orcahouse-db`, dbt-postgres, mart GraphQL API) is maintained on the [`legacy-postgresql-warehouse`](https://github.com/umccr/orcahouse/tree/legacy-postgresql-warehouse) branch.

## System Requirement

This is the monorepo for the _long-serving_ infrastructure of OrcaHouse. One OrcaHouse is one
unit of warehouse in one AWS account. Its stacks live under [infra](infra), grouped by kind
(`service`, `workload`, `shared`), and they mirror what you see in the AWS Console.

- How the repo is structured, and how to add a stack: [docs/architecture/structure.md](docs/architecture/structure.md)
- The end-to-end data flow: [docs/architecture](docs/architecture/README.md)

## Documentation

See [docs/](docs/README.md) for setup, architecture, spec-driven changes and decision records.
