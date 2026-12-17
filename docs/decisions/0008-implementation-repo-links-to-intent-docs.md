# 8. This repo is a system of implementation; link to the intent docs, never copy them

- Status: Accepted
- Date: 2026-12-15

## Context

This repo used to be the monorepo for the whole OrcaHouse project. It is now reduced to the
infrastructure as code of the warehouse. The rest of the documentation moved:

- [orcahouse-doc](https://github.com/umccr/orcahouse-doc): public. System design, data flow,
  glossary, user guide.
- [orcahouse-project](https://github.com/umccr/orcahouse-project): internal. Cross-repo
  architecture (C4), cross-repo decisions, internal docs, project issues.

Those two repos are the **system of intent**: what we build and why. This repo, like the other
technical repos, is a **system of implementation**: how it is built.

Pulling their content in here is tempting, especially for agents told to "read the doc repo and
then do X". It happened once: `docs/architecture/README.md` was filled from orcahouse-doc as
agent steering, mixing domain design (Data Vault layers, warehouse vocabulary, partial data
flow) into an IaC repo. The copy drifted, covered only one slice of the system, and loaded into
every agent session.

The alternative, keeping a local mirror of the system docs for convenience, was rejected for
those reasons.

## Decision

- This repo documents only the infrastructure implementation: stacks, their interfaces,
  deployment and operation.
- System design, domain vocabulary, data models, cross-repo architecture and project process
  stay in orcahouse-doc and orcahouse-project. Here we link to them; we do not copy, summarise or
  mirror them.
- Reading those repos for context is fine. Only infra-specific facts that result from it land
  here, in the stack README, `docs/` or an ADR.
- `docs/architecture/README.md` is a short pointer page, kept short by a pre-commit line cap.

## Consequences

- Each fact has one home, and agents load a small, infra-only context.
- Readers who want the big picture follow a link to another repo, and internal readers need
  access to the private orcahouse-project.
- A request to "bring the architecture docs in here" is answered here. Reversing it needs a new
  ADR.
