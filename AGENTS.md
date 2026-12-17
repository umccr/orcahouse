# Shared agent instructions

OrcaHouse holds the Terraform infrastructure of the UMCCR Redshift + data lake warehouse, in the
UniMelb warehouse account `115253169271`, region `ap-southeast-2`.
Architecture: [docs/architecture/README.md](docs/architecture/README.md).
Repo structure and stack layout: [docs/architecture/structure.md](docs/architecture/structure.md). Docs index: [docs/README.md](docs/README.md).

This file is the single source of agent rules for all agents. Kiro loads it natively,
`CLAUDE.md` imports it, and `.kiro/steering/` holds pointers only. Use plain links here,
not `@` imports.

## Before implementation

- Read the OpenSpec change under `openspec/changes/<name>/` for the work in progress, if
  there is one, and the current behaviour in `openspec/specs/`.
- Check `docs/` for architecture and decisions (`docs/decisions/`).
- Read the stack's own `README.md` and its entry in [stacks.yaml](stacks.yaml)
  before changing it. Search existing stacks and modules before creating new ones.

## Standards

- Respect files and directories whose names start with a dot (`.`); do not treat them as
  disposable or auto-generated unless proven so.
- Ask permission before reading `.env`, and never echo secret values.
- Ignore anything under `.local/` (at any depth) unless the user points you to a file there;
  it is local scratch, not part of the project.
- The warehouse holds clinical genomics metadata. Never copy query results, identifiers
  (subject, sample, library IDs) or other real records into code, specs, docs, commit
  messages or PRs. Use synthetic examples.
- Never hard-code secrets. Runtime credentials come from Secrets Manager (e.g.
  `orcahouse/dms/orcabus-db`) and SSM Parameter Store (`/orcahouse/*`). Some SSM parameters
  are created by hand and only referenced by Terraform.
- Do not bypass the pre-commit hooks or edit `.secrets.baseline` by hand
  (`make baseline` regenerates it).
- Work on a branch; the `no-commit-to-branch` hook blocks commits to `main`.

## Terraform rules

Setup and commands: [docs/dev/README.md](docs/dev/README.md).

- Each directory with a `backend "s3"` block is an independent root. There is no umbrella
  root; `cd` into a stack to run `terraform`.
- Put a stack under the right kind (`service/`, `workload/`, `shared/`); the rules are in
  [docs/architecture/structure.md](docs/architecture/structure.md) ([decision 0006](docs/decisions/0006-infra-by-stack-kind.md)).
- Be specific, not generic: prefer warehouse-specific code and pinned registry modules over new
  generic modules. Modules stay inside their stack (`modules/`). Never share a module across stacks
  ([decision 0007](docs/decisions/0007-terraform-modules-bounded-within-a-stack.md),
  [guide](docs/dev/terraform-modules.md)).
- Write Terraform as an inventory, not a program: a reader should be able to list a root's
  resources without running `plan`. Avoid branching and deep indirection; see the guidelines in
  [docs/dev/terraform-style.md](docs/dev/terraform-style.md). If a use case needs real control
  flow, raise it with a maintainer rather than working around Terraform.
- One directory per environment (`environments/<env>`), never a Terraform workspace
  ([decision 0003](docs/decisions/0003-environment-directories-no-workspaces.md)).
- Backend `key` follows `115253169271/orcahouse/<path under infra/>/terraform.tfstate`.
  When you add, move or remove a root, update `stacks.yaml` and run `make test-catalog`.
  Moving a root means moving its state: follow [docs/dev/move-a-stack.md](docs/dev/move-a-stack.md).
- Use `required_version >= 1.15.0`, AWS provider 6.x, `use_lockfile = true` and
  `encrypt = true`, and the standard default tags (`umccr-org:Product=OrcaHouse`,
  `umccr-org:Creator=Terraform`, `umccr-org:Service=OrcaHouse`,
  `umccr-org:Source=https://github.com/umccr/orcahouse`).
- The network is the existing `UomPrimaryVpc` (subnets `tag:Network=Private`, SG
  `UomPrimaryVpcEndpoints`). The OrcaBus DB is reached over PrivateLink. The `peer-main-vpc`,
  `transit-gateways` and `warehouse-vpc` stacks are not deployed: do not revive them, or add lock
  files to them, without confirming
  ([decision 0004](docs/decisions/0004-privatelink-to-orcabus-db.md)).
- Do not bump pinned versions casually, and do not pin what is deliberately unpinned
  (the transit-gateway module, the CI Terraform version) unless that is the task.
- Never run `terraform apply`, `destroy`, `import`, `state` or `init -migrate-state` unless
  told to. Deploying needs an admin SSO session (`iam:PassRole`). `plan` is the safe check.
- No public database endpoints. Redshift is reached through the bastion
  (`infra/service/ec2/warehouse-mgmt`).
- The legacy PostgreSQL warehouse is still live, maintained on the
  `legacy-postgresql-warehouse` branch. Do not assume a legacy component is gone from
  production because it is gone from `main`
  ([decision 0005](docs/decisions/0005-legacy-warehouse-on-branch.md)).
- The dbt project is in the sibling `umccr/orcavault` repo; this repo only runs it
  (`infra/workload/orcavault-run`). Its runner, `docker/runner/`, is a uv-managed Python project.

## Docs and specs

- This repo is a system of implementation: it documents only the infrastructure. The system of
  intent is [orcahouse-doc](https://github.com/umccr/orcahouse-doc) (public) and
  [orcahouse-project](https://github.com/umccr/orcahouse-project) (internal). Link to them; never
  copy, summarise or mirror their content here, even when a task says "read the doc repo and
  then do X". Keep only the infra-specific facts that result
  ([decision 0008](docs/decisions/0008-implementation-repo-links-to-intent-docs.md)).
- `docs/architecture/README.md` is a pointer page, capped at 30 lines by a pre-commit hook.
  Do not add system design, data flow or domain vocabulary to it.
- Do not grow `README.md`. It is the landing page, capped at 60 lines by a pre-commit hook.
  Put a new how-to or note in its own file, `docs/dev/<topic>.md`, and add one line for it to
  the Index in [docs/README.md](docs/README.md). Per-stack detail belongs in that stack's
  `README.md`.
- Stack docs follow [docs/dev/stack-docs.md](docs/dev/stack-docs.md): contracts in
  `openspec/specs/`, runbooks in `docs/ops/`, one `README.md` per stack from the template, and no
  other `.md` under `infra/`.
- Read [docs/README.md](docs/README.md) (where things go) before adding docs, and
  [docs/decisions/README.md](docs/decisions/README.md) before adding a decision record.
  Never edit an accepted decision; supersede it.
- Changes are specified with OpenSpec in `openspec/changes/<name>/`; do not hand-edit
  `openspec/specs/` outside a change.
- When archiving a change, promote structural outcomes to `docs/` and decisions to
  `docs/decisions/`.

## During implementation

- Keep changes narrowly scoped and do not change unrelated files.
- Do not weaken tests merely to make them pass.
- If a plan would replace or destroy a long-lived resource (a database, bucket, Glue
  database, Lake Formation grant, endpoint service) or move state, treat that as a design
  warning. Stop and consult a maintainer before going further.

## Before completion

- Validate each affected root, for example:

  ```bash
  terraform fmt -check && terraform validate && terraform plan
  make check                # pre-commit hooks
  make test-catalog         # when roots or backend keys change
  make test-runner          # when the OrcaVault runner changes
  ```

  CI (`make test-iac`) validates only `warehouse-mgmt` and `orcavault-run`; run `fmt` and
  `validate` yourself for other stacks.
- Check the final diff for accidental changes.
- Summarise assumptions, checks and known limitations.
