# OrcaHouse Infrastructure

<!-- Landing page only, capped at 60 lines by a pre-commit hook. Do not add content here: put a
     new how-to or note in its own docs/dev/<topic>.md and add one line to the Index in docs/README.md. -->

[![Pull Request Build Status](https://github.com/umccr/orcahouse/workflows/Pull%20Request%20Build/badge.svg)](https://github.com/umccr/orcahouse/actions/workflows/prbuild.yml)

The infrastructure as code (Terraform) of the OrcaHouse warehouse: a **system of implementation**.
What we build and why, the **system of intent**, lives in
[orcahouse-doc](https://github.com/umccr/orcahouse-doc) (public) and
[orcahouse-project](https://github.com/umccr/orcahouse-project) (internal docs and issues).

## Quickstart

Most of us develop with an agent (Claude Code or Kiro), spec first.

1. **Set up** (you run this; it is interactive):

   ```
   make install && make check
   aws sso login --sso-session unimelb   # any AWS login method
   ```

   Tools and Makefile targets: [docs/dev/README.md](docs/dev/README.md).

2. **Find your stack.** Each one is an independent root listed in [stacks.yaml](stacks.yaml);
   layout in [docs/architecture/structure.md](docs/architecture/structure.md).
   `cd` into it, then `terraform init && terraform plan`. Deploying needs an admin session.

3. **Make a change** with your agent, spec first: [docs/dev/spec-driven.md](docs/dev/spec-driven.md).

## Documentation

See [docs/](docs/README.md) for setup, architecture, spec-driven changes and decision records.
