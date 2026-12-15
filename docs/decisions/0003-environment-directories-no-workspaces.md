# 3. One directory per environment, no Terraform workspaces

- Status: Proposed
- Date: 2026-12-15 (recorded after the fact)

## Context

Several stacks are deployed to more than one environment (dev, prod) and sometimes to more
than one account. Terraform offers two ways to do this: workspaces in one root, or a separate
root per environment.

Recorded after the fact; the reasoning is reconstructed from the code and READMEs. Workspaces
were used in the legacy PostgreSQL warehouse (e.g. the Aurora "dev workspace" deploy,
[PR #143](https://github.com/umccr/orcahouse/pull/143)). The Redshift + data lake stacks built
from 2026 use `environments/<env>` directories instead, and `warehouse-vpc` notes "Does not use
terraform workspace".

## Decision

A multi-environment stack uses `{modules,environments/<env>}`: shared code in a module, and
one root per environment with its own backend key. We do not use Terraform workspaces.

## Consequences

- Each environment's state, backend key and variables are visible in the tree, and
  `infra/stacks.yaml` can catalog each root with its `env`.
- `cd` into a directory, not a `terraform workspace select`, chooses the environment, so it is
  harder to apply to the wrong one.
- Some wiring is repeated per environment directory.
