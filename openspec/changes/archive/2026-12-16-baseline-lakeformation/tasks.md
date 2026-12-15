# Tasks

Retrospective baseline: the stack already shipped (PRs #253, #261, #265, #269, #286, #292, #296,
#298), so the tasks below cover only capturing and checking the spec. No apply.

## 1. Verify spec against code

- [x] 1.1 Check each requirement in `specs/lakeformation/spec.md` against `environments/warehouse/*.tf`, `environments/umccr-prod/*.tf` and `modules/lakeformation-consumer/*.tf`; verified by reading them at 2888891
- [x] 1.2 `terraform plan` of `environments/warehouse` and `environments/umccr-prod`; verified: both report no changes

## 2. Docs

- [x] 2.1 Link the spec from `infra/service/lakeformation/README.md` (the README was already brought to the template in phase D step 4)

## 3. Validate

- [x] 3.1 Run `openspec validate baseline-lakeformation --strict` and verify it passes
- [x] 3.2 Run `terraform validate` on both roots and verify it passes. `terraform fmt -check` fails on `environments/warehouse/ram.tf` and `environments/umccr-prod/permissions.tf` (already on `main`); left as is, no HCL changed here
- [x] 3.3 Run `make check` and verify it passes

## Workflow follow-up

- Archive with `openspec archive baseline-lakeformation` to create `openspec/specs/lakeformation/spec.md`.
