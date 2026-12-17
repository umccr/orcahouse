# Documentation

Each fact lives in one place. Everything else links to it.

## Where things go

| Content                                   | Home                                    | Rule                                                   |
|-------------------------------------------|-----------------------------------------|--------------------------------------------------------|
| Setup, tooling, how-to recipes, notes     | [dev/](dev/README.md)                   | One topic per file. Add a line to the Index below.     |
| What this repo is, links to system docs   | [architecture/](architecture/README.md) | Pointer page. System design lives in orcahouse-doc.    |
| Repo structure: kinds, catalog, state keys | [architecture/structure.md](architecture/structure.md) | Living. Update with the stacks.                 |
| One stack: usage, deploy, operations      | `infra/<kind>/<stack>/README.md`        | Living, next to the code. Template: [dev/stack-docs.md](dev/stack-docs.md). |
| Runbooks and SOPs                         | [ops/](ops/README.md)                   | One procedure per file, `<prefix>-<task>.md`. Linked from the stack README. |
| Why a decision was made                   | [decisions/](decisions/README.md)       | High bar, numbered, immutable. Supersede, never edit.  |
| Current behaviour (requirements)          | `openspec/specs/`                       | Living. Updated only by archiving a change.            |
| In-flight change: proposal, design, tasks | `openspec/changes/<name>/`              | Archived to `openspec/changes/archive/` when done.     |
| Agent rules                               | `AGENTS.md`                             | Brief. Link here instead of duplicating. `CLAUDE.md` and `.kiro/steering/` are pointers only. |
| `README.md`                               | repo root                               | About one screen: links and Quickstart. Capped at 60 lines. |

## Promotion rule

Archiving an OpenSpec change merges its behaviour deltas into `openspec/specs/`. In the same
change, also:

- Update the design docs in `docs/` (`docs/architecture/structure.md` for stack layout) if the structure changed.
- Record each real decision as an ADR in `docs/decisions/`.

The archived change folder is history and is no longer maintained.

## Index

- [architecture/README.md](architecture/README.md): infrastructure view: what this repo is, links to the system docs
- [architecture/structure.md](architecture/structure.md): repo structure: stack kinds, where a new stack goes, catalog, state keys
- [dev/README.md](dev/README.md): setup: toolchain, AWS session, Makefile targets
- [dev/move-a-stack.md](dev/move-a-stack.md): move or rename a stack root, with its state
- [dev/terraform-modules.md](dev/terraform-modules.md): writing Terraform modules: bounded within a stack, patterns, conventions
- [dev/terraform-style.md](dev/terraform-style.md): Terraform style: write an inventory, not a program; guidelines
- [dev/stack-docs.md](dev/stack-docs.md): stack docs: where each kind of content goes, the stack README template
- [dev/spec-driven.md](dev/spec-driven.md): spec-driven changes with OpenSpec, and the coding agents (Kiro, Claude Code)
- [ops/README.md](ops/README.md): runbooks and SOPs to operate the stacks
- [decisions/](decisions/README.md): decision log
