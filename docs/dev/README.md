# Development setup

## Tools

We expect these dev tools on your `PATH`. The [Brewfile](../../Brewfile) is an example for
macOS (`brew bundle`); install them any other way that suits your OS.

- Terraform: https://developer.hashicorp.com/terraform/install
- aws-cli
- uv: for the OrcaVault runner (`make test-runner`)
- pre-commit, detect-secrets, trufflehog, ggshield: hooks and secret scanning
- GitHub CLI (`gh`): https://cli.github.com _(lets agents read issues and PRs; run `gh auth login` once)_
- OpenSpec CLI: https://openspec.dev _(spec-driven changes, see [spec-driven.md](spec-driven.md))_
- `make` _(optional; you can run the [Makefile](../../Makefile) commands directly)_

From the repo root, install the hooks once:

```
make install
```

## AWS session

Use your usual AWS CLI login (IAM Identity Center SSO). Any profile name in a README is an
example only; it signals that you need an authenticated session at that point. `plan` works
with a read session; deploying needs an admin session (`iam:PassRole`). Some stacks touch the
UMCCR prod account too, and their READMEs say so.

## Working on a stack

Each Terraform root is independent: `cd` into it and run `terraform` there. Read
[architecture/structure.md](../architecture/structure.md) for the kinds, the catalog and the state key
convention, and the stack's own README for how to deploy it.

## Makefile targets

| Target              | Does                                                              |
|---------------------|-------------------------------------------------------------------|
| `make install`      | Install pre-commit hooks                                          |
| `make check`        | Run pre-commit on all files                                       |
| `make update-hooks` | Bump hook revs (`pre-commit autoupdate`); run on purpose, in its own PR |
| `make scan`         | trufflehog verified-secret scan since `main`                      |
| `make deep`         | `scan` plus ggshield                                              |
| `make baseline`     | Regenerate the detect-secrets baseline                            |
| `make test-catalog` | Check that `stacks.yaml` lists every root once with a valid backend key |
| `make test-runner`  | ruff + pytest for the OrcaVault runner (uv)                       |
| `make test-iac`     | CI only: `fmt`/`validate`/`test` for `warehouse-mgmt` and `orcavault-run` |

The PR build ([prbuild.yml](../../.github/workflows/prbuild.yml)) runs pre-commit, trufflehog,
`test-catalog`, `test-runner` and `test-iac`. Other stacks are not checked by CI, so run
`terraform fmt` and `validate` yourself.
