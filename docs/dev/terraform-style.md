# Terraform style: an inventory, not a program

Terraform is declarative: the code states what should exist, and `plan` works out how to get
there. So write it to be read as an inventory. Reading a root, an operator should be able to list
the AWS resources it will deploy without running `plan` or following calls across files.

**Don't write Terraform as if it were Python or TypeScript.** Branching, indirection and clever
abstractions that are normal in a general-purpose language make Terraform hard to review and risky
to operate. Each branch and each hop adds to the cognitive load of the person reading it, often an
operator in the middle of an incident, who needs to know at a glance what is deployed. When the
logic doesn't fit flat, declarative code, that is a sign the tool doesn't fit (see
[When Terraform doesn't fit](#when-terraform-doesnt-fit)).

This complements [terraform-modules.md](terraform-modules.md): be specific, not generic.

## The test

Before you open a PR, ask: **can a reviewer list the resources this root creates, and their
names, just by reading it?** If the answer needs `plan`, a debugger's patience, or more than one
hop through modules and locals, simplify.

## Repetition is fine; branching is not

- **Fine: data-driven repetition.** One list in, N resources of the same shape out, with
  `for_each` over a list or map you can read in `locals`. Example: the Lake Formation grants in
  `infra/service/lakeformation/environments/warehouse`, one grant per database.
- **Discouraged: logic-driven branching.** Logic that decides *whether* a resource exists or
  *what shape* it has, so the reader has to evaluate it to know what is deployed.

Explicit duplication is accepted. Two environment files that look alike (`dev.tf` and `prod.tf`
in `infra/service/s3/*`) are easier to read and safer to change than one parameterised abstraction.

## Guidelines

| Don't | Do |
| --- | --- |
| `count = var.enabled ? 1 : 0` toggles, to switch resources on per environment | Put the resource only in the environment root that needs it ([decision 0003](../decisions/0003-environment-directories-no-workspaces.md)) |
| Nested ternaries (`a ? (b ? x : y) : z`) | A literal value per environment, or a small map looked up by one key |
| `dynamic` blocks built from computed or nested maps | Write the nested blocks out; use `dynamic` only over a plain list you can read |
| `for_each` over `flatten` of `flatten`, or a `for` expression longer than a few lines | Name the intermediate values in `locals`, or list the items literally |
| A module that wraps another module, or a module calling modules | One level of module per stack ([terraform-modules.md](terraform-modules.md)) |
| A generic module with many optional variables, most defaulted, to cover every case | Specific resources for this stack's need ([decision 0007](../decisions/0007-terraform-modules-bounded-within-a-stack.md)) |
| Resource names built from several variables and functions across files | A readable name pattern in one place; a reader should be able to grep for the name |
| `try()`, `can()` or `lookup()` defaults hiding whether a value is set | Required, typed variables with a `validation` block |
| Logic moved into `null_resource`, `local-exec` or `external` data sources | Native resources, or move the logic out of Terraform |
| Values decided by `terraform.workspace` | Environment directories ([decision 0003](../decisions/0003-environment-directories-no-workspaces.md)) |

None of these is banned outright: each needs a reason a reviewer accepts. The more of them a
change has, the more likely the design is wrong.

## When Terraform doesn't fit

If a use case needs real control flow, loops over things only known at apply time, or deep
composition, it may not belong in declarative Terraform. Options, roughly in order:

1. **Move the logic into the application:** a Lambda, a Step Functions state machine, the
   runner. The infrastructure then stays a flat inventory.
2. **Use an imperative IaC tool** such as Pulumi or AWS CDK for that part.

A second IaC tool brings a second state system and toolchain, and stacks coupled across tools by
name. So it is a maintainer decision, recorded in a decision record
([docs/decisions](../decisions/README.md)), not a choice made in one PR. Raise it with a
maintainer early, while it is still a design question.
