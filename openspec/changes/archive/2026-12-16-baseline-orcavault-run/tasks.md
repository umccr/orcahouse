# Tasks

Retrospective baseline: the stack already shipped (PRs #282, #288, #289, #291, #294, #297, #298,
#301), so the tasks below cover only capturing and checking the spec and restructuring the docs.
No apply.

## 1. Verify spec against code

- [x] 1.1 Check each requirement in `specs/orcavault-run/spec.md` against `modules/orcavault-run/*.tf` (state machine, schedule, alarm, results bucket, Athena table, Lake Formation grants) and `environments/{dev,prod}/main.tf`; verified by reading them at 6c64a2d
- [x] 1.2 Check the request, outcome, event and unload requirements against the runner (`docker/runner/orcavault_runner/request.py`, `results.py`, `run.py`, `unload.py`, `__main__.py`); verified by reading them at 6c64a2d
- [x] 1.3 Check the spec against a `terraform plan` of `account-wide`, `environments/dev` and `environments/prod`; verified: all three report no changes
- [x] 1.4 Check that the mart unload plan shipped before deleting it; verified: prod's last five runs succeeded with `unloadOutcome` `succeeded`, and the OrcaGlue job ran only from its event trigger

## 2. Docs

- [x] 2.1 Restructure `infra/workload/orcavault-run/README.md` into Purpose, Roots, Deploy, Operating and Limits; verified by reading it
- [x] 2.2 Move `docs/initial-load.md` to `docs/ops/orcavault-run-initial-load.md`, and split the release, rerun, run-by-hand and run-results procedures into `docs/ops/orcavault-run-*.md`, each with a back-link; index them in `docs/ops/README.md`
- [x] 2.3 Fold `docs/mart-unload-plan.md` into design.md and delete it; move the diagram next to the README; remove the stack's `docs/` folder
- [x] 2.4 Remove the `stack-docs-layout` hook's exclude for `orcavault-run/docs/`; verified by the hook passing on all files
- [x] 2.5 Fix the link from `infra/service/glue-crawler/orcabus-db/README.md` to the removed README section; verified by no references to the old anchors or files remaining

## 3. Validate

- [x] 3.1 Run `openspec validate baseline-orcavault-run --strict` and verify it passes
- [x] 3.2 Run `terraform fmt -check` and `terraform validate` on the three roots and verify they pass (no HCL changed)
- [x] 3.3 Run `make check` and verify it passes
- No `make test-runner`: the runner did not change.

## Workflow follow-up

- Archive with `openspec archive baseline-orcavault-run` to create `openspec/specs/orcavault-run/spec.md` and apply the `notification` delta.
