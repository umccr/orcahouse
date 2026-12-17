# 7. Terraform: specific over generic, modules bounded within a stack

- Status: Accepted
- Date: 2026-12-15 (recorded after the fact)

## Context

This repo deploys and operates one production warehouse. Its Terraform is **application code**:
it runs, and it tracks a serious production operation. It is not **library code** written for
many consumers to include. Developers tend to abstract too eagerly and too early, turning
warehouse-specific code into generic, reusable modules "in case". That adds indirection, inputs
and test surface, and it hides what is actually deployed.

In application code, [DRY](https://en.wikipedia.org/wiki/Don%27t_repeat_yourself) is the norm:
shared code removes duplication cheaply. In infrastructure code, a module shared across stacks
also shares their blast radius. A wrong assumption or a change in technology in that one module
can take down production in a stack that never meant to change. It also ties the lifecycles of
stacks that have different concerns.

## Decision

- Be specific, not generic. Write code for the warehouse's own requirements and operation, not
  for other users or for imagined use cases.
- Infrastructure code is [WET](https://en.wikipedia.org/wiki/Don%27t_repeat_yourself#WET)
  across stacks. Where two stacks need similar code, copy it.
- A module lives in its stack's `modules/` directory and is called only by that stack's
  roots, through a relative `../../modules/<name>`.
- There is no cross-stack `common/` or shared module directory.
- For a generic building block, prefer a well-known, well-tested public registry module (for
  example from [terraform-aws-modules](https://github.com/terraform-aws-modules)) to writing
  your own. Pin it to an exact `version`.
- A generic, reusable module that someone wants to write belongs in its own repository, with
  its own lifecycle, and is used here at a pinned version. It is not developed in this repo.

How to write modules: [docs/dev/terraform-modules.md](../dev/terraform-modules.md).

## Consequences

- The code reads as what is deployed. Reviewers see the warehouse's resources, not an
  abstraction around them.
- Some code is duplicated across stacks, which is accepted.
- A module change reaches only one stack's environments. `plan` in those roots shows its full
  impact.
- A stack can move as a whole, since its relative paths stay inside it
  ([0006](0006-infra-by-stack-kind.md)).
- Upgrading a registry module is a deliberate change, reviewed with its `plan`.
- Generic modules, where they exist, are maintained and tested elsewhere.
- A suggestion to "extract a common module" or "make this generic" is answered here. Reversing
  it needs a new ADR.
