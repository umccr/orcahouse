# Tasks

Retrospective baseline: the stacks already shipped (PRs #232, #234, #235, #249, #257, #266, #280,
#284, #292, #297), so the tasks below cover only capturing and checking the spec, and the
runbook. No apply.

## 1. Verify spec against code

- [x] 1.1 Check each requirement in `specs/cdc-ingest/spec.md` against `infra/service/dms/orcabus-db/*.tf`, `infra/service/glue-crawler/orcabus-db/*.tf` and `infra/service/vpc/endpoint-services/orcabus-db/*.tf`; verified by reading them at e300c61
- [x] 1.2 Check the output layout against the landing zone; verified by one object key: `orcabus/v1/cdc/<database>/public/<table>/YYYY/MM/DD/`
- [x] 1.3 Check the wiring requirement against PR #292's files and the database lists in `lakeformation/environments/warehouse`, `orcavault-run/environments/{dev,prod}` and `notification/environments/prod`; verified by reading them
- [x] 1.4 `terraform plan` of `dms/orcabus-db` and `glue-crawler/orcabus-db`; verified: both report no changes
- [x] 1.5 `terraform plan` of `vpc/endpoint-services/orcabus-db`; verified: no changes (the NLB target still matches the cluster endpoint IP)

## 2. Docs

- [x] 2.1 Add `docs/ops/cdc-ingest-add-source.md` (the PR #292 recipe in dependency order) and index it in `docs/ops/README.md`
- [x] 2.2 Link the runbook from the dms, glue-crawler, lakeformation, orcavault-run and notification READMEs, and the spec from the three capability stacks

## 3. Validate

- [x] 3.1 Run `openspec validate baseline-cdc-ingest --strict` and verify it passes
- [x] 3.2 Run `terraform validate` on the three roots and verify it passes. `terraform fmt -check` fails on `dms/orcabus-db/dms.tf` (comment alignment, already on `main`); left as is, no HCL changed here
- [x] 3.3 Run `make check` and verify it passes

## Workflow follow-up

- Archive with `openspec archive baseline-cdc-ingest` to create `openspec/specs/cdc-ingest/spec.md`.
