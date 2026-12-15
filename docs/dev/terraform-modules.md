# Writing Terraform modules

## Be specific, not generic

This repo's Terraform is application code. It deploys and runs one production warehouse. It is
not library code for others to include. So write for the warehouse's own requirements and
operation, not for an imagined general case.

- **Don't abstract early.** Write the specific resources first. Make a module only for the
  multi-environment case (see [When to make a module](#when-to-make-a-module)).
- **Reuse before you write.** For a generic building block, use a well-known, well-tested
  registry module, pinned (see [Registry modules](#conventions)):
  - [Terraform Registry](https://registry.terraform.io/?product_intent=terraform)
  - [terraform-aws-modules on the Registry](https://registry.terraform.io/search/modules?namespace=terraform-aws-modules)
    ([GitHub](https://github.com/terraform-aws-modules))
- **Want a generic module?** Build it in a separate repository with its own tests and releases,
  and use it here at a pinned version. Generic modules are not developed in this repo.

Why: [decision 0007](../decisions/0007-terraform-modules-bounded-within-a-stack.md).

## The rule

A module stays inside its stack. It lives in the stack's `modules/` directory and is called only
by that stack's roots. Never share a module across stacks: if two stacks need similar code, copy
it. Or make it generic, publish it from a separate repository, and use it here as a module at a
pinned version. A module shared across stacks would also share their blast radius, so one mistake could
break prod in a stack that didn't mean to change. Why:
[decision 0007](../decisions/0007-terraform-modules-bounded-within-a-stack.md).

## Patterns

**One stack, shared module, many environments.** The stack's environment roots call the same
module, so dev and prod differ only by their inputs.

```
infra/service/redshift/
├── modules/redshift-serverless/
└── environments/{dev,prod}/     # module "..." { source = "../../modules/redshift-serverless" }
```

Examples: `infra/service/{redshift,aurora,lakeformation}`, `infra/service/glue-crawler/orcavault-db`,
`infra/shared/notification`, `infra/workload/orcavault-run`.

**Many stacks, share nothing.** Flat, use-case-specific roots with no modules. Similar code is
copied, not shared. Examples: `infra/service/s3/*`, `infra/service/ec2/*`,
`infra/service/dms/orcabus-db`.

**Mix and match.** Both patterns can sit under one AWS service. In
`infra/service/glue-crawler`, `orcabus-db` is a flat root and `orcavault-db` uses a module with
environments.

## When to make a module

Make a module when the same stack is deployed to more than one environment. Don't make one to
share code between two different stacks: copy the code instead. Or make it generic in a separate
repository and use it here at a pinned version.

## Conventions

- **Layout**: `main.tf`, `variables.tf` and `outputs.tf`, plus one file per concern (`iam.tf`,
  `s3.tf`, `stepfunctions.tf`, …). See `infra/workload/orcavault-run/modules/orcavault-run`.
- **No `provider` or `backend` block in a module.** They belong in the environment root. A
  module may declare `required_version` and `required_providers` with a minimum version. Where a
  module needs a second provider, the root passes an aliased provider through `providers = {}`.
- **Inputs and outputs**: every `variable` and `output` has a `description`, and every
  `variable` has a `type`. Add a `validation` block where a bad value would be costly.
- **Environment differences come in as inputs.** A module never guesses its environment.
- **Secrets and hand-made parameters** are looked up by name (Secrets Manager, SSM), never
  hard-coded. See the Standards in [AGENTS.md](../../AGENTS.md#standards).
- **Refactors**: when you move resources into or out of a module, add `moved` blocks so that
  `plan` stays clean. See `infra/service/aurora/environments/dev/moved.tf`.
- **Tests**: `terraform test` with `mock_provider`, in `test_<name>.tftest.hcl` next to the
  module. See `infra/workload/orcavault-run/modules/orcavault-run`. To run it in CI, add it to
  `make test-iac`.
- **Registry modules**: pin an exact `version`. The transit-gateway module is a deliberate
  exception, in a stack that is not deployed (see [AGENTS.md](../../AGENTS.md#terraform-rules)).

## Checklist: a new module

1. Create `modules/<name>/` inside the stack.
2. Call it from each environment root with `source = "../../modules/<name>"`.
3. Run `terraform fmt -check && terraform validate && terraform plan` in each root, then
   `make check`.
4. Write or update the stack's `README.md`.
