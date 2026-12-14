# Tech Stack & Conventions

OrcaHouse is infrastructure-as-code for the Redshift + data lake warehouse. Region is **`ap-southeast-2`** everywhere.

## Infrastructure — Terraform

- Each Terraform root under `infra/<kind>/` is an independent root module with its own S3 backend (key convention in `infra/README.md`). There is no umbrella root; `cd` into a stack to run `terraform`.
- Account `115253169271`: state bucket `terraform-states-363226301494-ap-southeast-2-an` (key prefix `115253169271/orcahouse/<path>/`), `use_lockfile = true` + `encrypt = true`, `required_version >= 1.15.0`, **AWS provider 6.x**, and **no workspaces** — one directory per environment under `environments/`. Network is the pre-existing `UomPrimaryVpc` (subnets `tag:Network=Private`, SG `UomPrimaryVpcEndpoints`).
- Don't add a Terraform workspace to a stack; add an `environments/<env>` directory instead.
- Terraform is installed via `infra/Brewfile` (`hashicorp/tap/terraform`).
- Standard default tags: `umccr-org:Product=OrcaHouse`, `umccr-org:Creator=Terraform`, `umccr-org:Service=OrcaHouse`, `umccr-org:Source=https://github.com/umccr/orcahouse`.
- Only `infra/service/ec2/warehouse-mgmt` and `infra/workload/orcavault-run` are validated in CI (`make test-iac`, with mock providers where tests exist). Other stacks are not fmt/validate-checked by CI — run `terraform fmt`/`validate` yourself before committing IaC changes.

### Known IaC gaps (don't "fix" without checking)
- Non-deployed stacks (`infra/service/vpc/{peer-main-vpc,transit-gateways,warehouse-vpc}`) deliberately have no `.terraform.lock.hcl`. `infra/service/glue-crawler/orcavault-db/environments/prod` is also missing one.
- Unpinned by design or by oversight: the transit-gateway module (no version), the CI Terraform version. Pin deliberately, not reflexively.

## Transformation — dbt

The dbt project is the **dbt-redshift** project in the sibling `umccr/orcavault` repo (IAM auth, port 5439). This repo only runs it (`infra/workload/orcavault-run`). The legacy dbt-postgres project is on the `legacy-postgresql-warehouse` branch.

## Secrets, SSM, credentials

- Never hard-code secrets. Runtime credentials come from **Secrets Manager** (e.g. `orcahouse/dms/orcabus-db`) and **SSM Parameter Store** (`/orcahouse/*`).
- Some SSM parameters are created manually in the console, then referenced by Terraform — not managed by Terraform.
- Aurora and Redshift use provider-managed master/admin passwords (`manage_master_user_password` / `manage_admin_password`).

## Access & operations

- No public database endpoints. Reach Redshift through the bastion (`infra/service/ec2/warehouse-mgmt`) via SSM port-forwarding or EC2 Instance Connect Endpoint tunnels.
- Human access is IAM Identity Center SSO roles. Deploying needs an admin session (`iam:PassRole`); non-admins ask for a deploy.
- Daily OrcaVault run (`infra/workload/orcavault-run`), per environment at 03:00 Australia/Melbourne: one state machine crawls the `orcabus-db` CDC crawlers, which have no schedules of their own, then runs dbt, and sends the `OrcaVaultRunFinished` EventBridge event.

## Repo-wide tooling & commands

Root `Makefile`:
- `make install` — install pre-commit hooks (+ autoupdate).
- `make check` — run pre-commit on all files.
- `make scan` / `make deep` — secret scanning (trufflehog `--only-verified`; `deep` adds ggshield).
- `make baseline` — regenerate the detect-secrets baseline.
- `make test-runner` — ruff + pytest for the OrcaVault runner (uv).
- `make test-iac` — CI-only Terraform `fmt -check`/`validate`/`test` for `warehouse-mgmt` and `orcavault-run`.

## Code style & safety

- **pre-commit enforces**: no commits to `main`/`master`/`release/*`, no AWS credentials or private keys, JSON/YAML validity, and detect-secrets against `.secrets.baseline`.
- Do not commit directly to `main` — use a branch and a PR. The PR build (`.github/workflows/prbuild.yml`) runs pre-commit, trufflehog, `make test-runner`, and `make test-iac`.
- Keep the detect-secrets baseline current.
- Don't bump pinned versions casually. Where versions are deliberately unpinned, leave them unless the task is specifically to pin them.
