# 2. Spec-driven changes with OpenSpec

- Status: Proposed
- Date: 2026-12-15

## Context

Developers use two coding agents, Kiro (`kiro-cli`) and Claude Code. We want a spec-driven
workflow in which both feel native, with specs owned by the repository rather than by one
agent. This repo had three Kiro steering docs (product, structure, tech) and no shared agent
rules for Claude Code.

On 2026-11-25 the warehouse team compared Kiro specs, OpenSpec, GitHub Spec Kit and BMAD, and
agreed to pilot OpenSpec in the technical warehouse repos and revisit it if it doesn't work.
OrcaNexus, OrcaVault and OncoVault were set up first; this repo follows the OrcaVault layout
([orcahouse-project#96](https://github.com/umccr/orcahouse-project/issues/96)).

## Decision

We use OpenSpec, initialised for both agents (`openspec init --tools kiro,claude`, project scope).

- In-flight work lives in `openspec/changes/<name>/`; archiving merges behaviour into
  `openspec/specs/`.
- Agent rules live in `AGENTS.md`, which Kiro loads natively and `CLAUDE.md` imports.
  `.kiro/steering/` holds pointers only; the old steering content moved to `AGENTS.md` and
  `docs/architecture/`.
- Long-lived context stays outside OpenSpec, in team-owned `docs/`:
  architecture and repo structure in `docs/architecture/`, decisions in `docs/decisions/`.

How we work with it: [docs/dev/spec-driven.md](../dev/spec-driven.md).

## Consequences

- Both agents get the same OpenSpec skills and read the same specs.
- `openspec/specs/` starts empty. Existing stacks get a baseline change when their behaviour
  is next changed, or earlier when other stacks, repos or accounts depend on their contract.
- Specs are plain Markdown in Git, so a later move to another framework changes the workflow
  wrapper, not the content.

## References

- [Warehouse meeting 2026-11-25](https://github.com/umccr/management-knowledgebase/blob/main/PlatformServices/Meetings/Project/2026-11-25-warehouse.md)
  (knowledge base, private repository): framework comparison and the decision to pilot OpenSpec.
- [OrcaVault decision 0002](https://github.com/umccr/orcavault/blob/main/docs/decisions/0002-adopt-openspec.md).
