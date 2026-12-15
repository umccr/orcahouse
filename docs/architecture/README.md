# Architecture: infrastructure view

<!-- Pointer page only, capped at 30 lines by a pre-commit hook. Do not copy system design, data flow
     or domain vocabulary from orcahouse-doc or orcahouse-project here: link to them (docs/decisions/0008). -->

This repo is a **system of implementation**: the infrastructure as code (Terraform) of the UMCCR
warehouse. It deploys and runs the warehouse; it does not own the data models, the ETL code or
the system design.

The **system of intent** (what we build and why) lives elsewhere:

- [orcahouse-doc](https://github.com/umccr/orcahouse-doc), for the general public: system design,
  data flow, glossary and user guide
- [orcahouse-project](https://github.com/umccr/orcahouse-project), internal: cross-repo
  architecture (C4), decisions, internal docs and project issue tracking

In this repo:

- Stack layout: [structure.md](structure.md)
- One stack's design and operations: its `infra/<kind>/<stack>/README.md`
