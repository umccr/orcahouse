# 3. One directory per environment, no Terraform workspaces

- Status: Accepted
- Date: 2026-12-15 (recorded after the fact)

## Context

Several stacks are deployed to more than one environment (dev, prod) and sometimes to more
than one account. Terraform offers several ways to do this: workspaces in one root, each
environment's resources written out in one root, or a separate root per environment.

Recorded after the fact; the reasoning is reconstructed from the code and READMEs. Workspaces
were used in the legacy PostgreSQL warehouse (e.g. the Aurora "dev workspace" deploy,
[PR #143](https://github.com/umccr/orcahouse/pull/143)). Most Redshift + data lake stacks built
from 2026 use `environments/<env>` directories instead, and `warehouse-vpc` notes "Does not use
terraform workspace". A few simple stacks were written with a file per environment in one root
(`dev.tf`, `prod.tf`), which puts dev and prod in one state.

## Decision

- A stack deployed to several environments has one root per environment, in
  `environments/<env>`, each with its own backend key and state.
- A module is optional. Use one, in the stack's `modules/`, when the environments share wiring;
  otherwise each environment root holds its resources written out
  ([decision 0007](0007-terraform-modules-bounded-within-a-stack.md): duplication is accepted).
- We do not use Terraform workspaces, nor several environments in one root.

## Design Tradeoff

| | Workspaces | Files per environment in one root (`dev.tf`, `prod.tf`) | **A directory per environment** (chosen) |
| --- | --- | --- | --- |
| State | one per workspace, same backend config | **one for dev and prod** | one per environment |
| Blast radius | one environment, if the right workspace is selected | a dev change is planned and applied with prod | one environment |
| Apply dev first | yes | no | yes |
| Which environment am I on? | hidden in `terraform workspace show` | both, always | the directory you are in |
| Catalog (`stacks.yaml`) | can't list an environment as a root | one entry, `env: all` | one entry per environment |

## Consequences

- Each environment's state, backend key and variables are visible in the tree, and
  `stacks.yaml` catalogs each root with its `env`.
- `cd` into a directory, not a `terraform workspace select`, chooses the environment, so it is
  harder to apply to the wrong one, and dev can be applied before prod.
- Some code is repeated per environment directory.
- The stacks first written with `dev.tf` and `prod.tf` in one root (`athena/workgroup`,
  `s3/landing-zone`, `s3/oncovault`, `s3/orcahouse-cache`, `s3/orcavault`,
  `s3/orcavault-run-results`) were split into `environments/<env>` on 2026-12-17, by import
  and `removed` blocks, with no resource replaced.
