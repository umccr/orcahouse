# Architecture decision records

**ADR** stands for _Architecture Decision Record_: a short note of one significant decision,
why it was made, and what it changes. Each file in this folder is one ADR.

Use [0000-template.md](0000-template.md). Accepted ADRs are not edited; supersede them with a
new one and update the old one's status to point to it.

## When to write an ADR

Keep the bar high. Write one only when the decision is hard or costly to reverse **and**
someone will plausibly ask "why?" later.

Write an ADR for:

- Account, network and connectivity: which VPC, how sources and consumers are reached.
- Stack layout and state: stack kinds, environments, state keys and backends.
- Platform and tooling choices: warehouse engine, IaC tool, major provider upgrades.
- Cross-cutting behaviour: data sharing (Lake Formation, RAM), access, the daily run's contract.
- Deliberately rejected or deferred options that people will keep suggesting.

Do not write an ADR for:

- Details of one stack or change. They stay in the OpenSpec change or the stack README.
- Anything easily changed in a single PR without wider impact.
- Naming, formatting or style. Those belong in `AGENTS.md`.
- Recipes or current behaviour. Those belong in `docs/` or `openspec/specs/`.

Quick test: if you cannot name a realistic alternative that was considered, it is probably
not an ADR.

## How

- Copy the template, take the next number, and name the file `NNNN-short-title.md`.
- Keep it short: Context, Decision, Consequences. Link instead of repeating other docs.
- Do not invent history. If the reasoning is reconstructed, say so in the text.
- Add a row to the index below in the same change.
- Reversing a decision means a new ADR that supersedes the old one. Never edit an accepted one.

## Index

Status values: Proposed, Accepted, Superseded by NNNN.

| #    | Decision                                                                 | Status   |
|------|--------------------------------------------------------------------------|----------|
| 0001 | [Record architecture decisions](0001-record-architecture-decisions.md)   | Accepted |
| 0002 | [Spec-driven changes with OpenSpec](0002-adopt-openspec.md)               | Accepted |
| 0003 | [One directory per environment, no Terraform workspaces](0003-environment-directories-no-workspaces.md) | Accepted |
| 0004 | [PrivateLink to the OrcaBus DB, not VPC peering or transit gateway](0004-privatelink-to-orcabus-db.md) | Accepted |
| 0005 | [Keep the legacy PostgreSQL warehouse on a branch](0005-legacy-warehouse-on-branch.md) | Accepted |
| 0006 | [Group infra/ by stack kind, with a catalog](0006-infra-by-stack-kind.md) | Accepted |
| 0007 | [Terraform: specific over generic, modules bounded within a stack](0007-terraform-modules-bounded-within-a-stack.md) | Accepted |
| 0008 | [System of implementation: link to the intent docs, never copy them](0008-implementation-repo-links-to-intent-docs.md) | Accepted |
| 0009 | [Buckets are standalone service stacks, first in and last out](0009-buckets-are-standalone-service-stacks.md) | Accepted |
