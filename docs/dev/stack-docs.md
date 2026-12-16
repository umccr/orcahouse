# Stack docs

Where each kind of content about a stack goes, and the shape of a stack README. One home per
kind of content; everything else links to it. Piloted on `infra/shared/notification`
(`openspec/changes/archive/2026-12-16-baseline-notification/`).

## Where things go

| Kind | Home |
|---|---|
| **Contract**: what the stack promises others (events, outcomes, schedules, alerts, access) | `openspec/specs/<capability>/spec.md`. The README links to it |
| **Change plan**: flow, deploy order, rollback | `openspec/changes/<name>/`, archived when done. Never in stack docs |
| **Significant why** | `docs/decisions/` ([when to write one](../decisions/README.md#when-to-write-an-adr)) |
| **Stack-local why** | `design.md` of the change that introduced it |
| **Runbook / SOP**: any procedure beyond a few commands, or with a manual or cross-account step | `docs/ops/<prefix>-<task>.md`, indexed in [docs/ops/README.md](../ops/README.md) |
| **Short day-2 tasks** | The stack README, `## Operating` |
| **Reference, limits, gotchas** | The stack README, `## Limits` |
| **Concepts, tutorials, system design** | Not here: link to AWS docs or the intent repos ([decision 0008](../decisions/0008-implementation-repo-links-to-intent-docs.md)) |
| **Rules already in `AGENTS.md`** (network, fmt/validate, tags) | Not repeated in stack READMEs |

The only `.md` under `infra/` is each stack's `README.md`; there is no `docs/` folder inside a
stack (the `stack-docs-layout` pre-commit hook checks this). Diagram images sit next to the
stack README.

`docs/ops/` pairs with `docs/dev/`: dev is how to build and change the warehouse, ops is how to
run it.

## Names

- **Stack id**: the stack's path under `infra/<kind>/`, with `/` → `-`. Examples: `notification`,
  `orcavault-run`, `dms-orcabus-db`, `ec2-warehouse-mgmt`, `vpc-endpoint-services-orcabus-db`.
  Short names alone collide (`orcabus-db` is in dms, glue-crawler and vpc/endpoint-services).
- **Runbook prefix**: the stack id for a one-stack procedure; the capability name for one that
  spans stacks (e.g. `cdc-ingest-add-source.md`), which lists the stacks in
  [dependency order](../architecture/structure.md#dependency-order).
- **Capability** (spec name): one per behaviour. Usually one stack, named by its stack id
  (`notification`); named by the behaviour when it spans stacks (`cdc-ingest`). The change's
  `design.md` names the affected roots.

## Which stacks get a spec

A stack gets a baseline spec when others (another stack, repo or account) consume a contract
from it and a silent break would be costly. Otherwise it gets one on demand, just before its
behaviour changes. Plain resource stacks (e.g. an S3 bucket) get none. How to write a baseline:
[spec-driven.md](spec-driven.md#existing-stacks-baseline-changes).

Learned in the pilot:

- Write the spec from the Terraform and a `plan` (expect no changes), not from the old docs.
- Refer to files by repo path in backticks, not relative links: the spec moves when the
  change is archived.
- Keep each requirement under 500 characters (`openspec validate --strict` warns, and strict
  fails on warnings). Put lists and examples in scenarios, or split the requirement.
- Do not restate another stack's contract; name it and where it is defined.

## README template

One README per stack: in the directory that holds `environments/`, or in the single root. No
per-environment READMEs. Headings are fixed, in this order; leave out a section the stack has
nothing for. A simple stack is Purpose + Deploy.

1. `# <Stack name>` and the purpose in 2–3 lines; link to the spec if it has one. One diagram
   allowed.
2. `## Roots`: each root (environment, account-wide, modules) and what it applies.
3. `## Deploy`: plan/apply, first-time steps.
4. `## Operating`: short day-2 tasks; links to its `docs/ops/<stack-id>-*.md` runbooks and to
   any cross-stack runbook that touches it.
5. `## Limits`: known limits and gotchas.

Links go both ways: the README's Operating section lists its runbooks, and each runbook's first
line links back to its stack:

```markdown
Stack: [infra/shared/notification](../../infra/shared/notification/README.md)
```

Example: [infra/shared/notification/README.md](../../infra/shared/notification/README.md).
