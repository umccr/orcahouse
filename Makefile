install:
	@pre-commit install

# Bump the hook revs in .pre-commit-config.yaml. Run on purpose, in its own chore PR.
update-hooks:
	@pre-commit autoupdate

check: install
	@pre-commit run --all-files

scan:
	@trufflehog --debug --only-verified git file://./ --since-commit main --branch HEAD --fail

deep: scan
	@ggshield secret scan repo .

baseline:
	@detect-secrets scan --exclude-files '^(.venv/|.local/|.terraform/|terraform.tfstate.d/|dbt_packages/|logs/)|package-lock.yml' > .secrets.baseline

# Every Terraform root is listed once in infra/stacks.yaml, with a backend key that follows the convention.
test-catalog:
	@python3 infra/check_catalog.py

# The OrcaVault runner using uv, see infra/workload/orcavault-run/README.md.
test-runner:
	@(cd infra/workload/orcavault-run/docker/runner && uv run --locked ruff check && uv run --locked ruff format --check && uv run --locked pytest)

# NOTE: not suitable target for local running but specifically setup for anonymous CI runner  ~victor
test-iac:
	@(cd infra/service/ec2/warehouse-mgmt && terraform init -backend=false && terraform fmt -check && terraform validate && terraform test)
	@(cd infra/workload/orcavault-run/modules/orcavault-run && terraform init -backend=false && terraform fmt -check && terraform validate && terraform test)
	@(cd infra/workload/orcavault-run/account-wide && terraform init -backend=false && terraform fmt -check && terraform validate)
	@(cd infra/workload/orcavault-run/environments/dev && terraform init -backend=false && terraform fmt -check && terraform validate)
	@(cd infra/workload/orcavault-run/environments/prod && terraform init -backend=false && terraform fmt -check && terraform validate)
