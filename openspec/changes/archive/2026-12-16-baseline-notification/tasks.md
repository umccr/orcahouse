# Tasks

Retrospective baseline: the stack already shipped (PRs #274, #278, #283, #292, #297), so the
tasks below cover only capturing and checking the spec and restructuring the docs. No apply.

## 1. Verify spec against code

- [x] 1.1 Check each requirement in `specs/notification/spec.md` against `modules/notification-rules/*.tf`, `modules/publisher-role/*.tf`, `modules/target-dlq/*.tf` and `environments/{dev,prod}/main.tf`; verified by reading them on `main` at 09d6bcf
- [x] 1.2 Check the OrcaVault run requirements against the run event in `infra/workload/orcavault-run/README.md` ("The run event"); verified by reading it at 09d6bcf
- [x] 1.3 Check the spec against a `terraform plan` of each root; verified: dev and prod both report no changes

## 2. Docs

- [x] 2.1 Restructure `infra/shared/notification/README.md` into Purpose, Roots, Deploy, Operating and Limits; verified by reading it
- [x] 2.2 Delete `infra/shared/notification/ARCHITECTURE.md`; verified by no references to it remaining (`grep -rn ARCHITECTURE.md`)
- [x] 2.3 Move `CROSS_ACCOUNT_TOPIC_POLICY.md` to `docs/ops/notification-cross-account-topic-policy.md` with a back-link to the stack, add `docs/ops/README.md` and its line in the `docs/README.md` Index; verified by no references to the old name remaining

## 3. Validate

- [x] 3.1 Run `openspec validate baseline-notification --strict` and verify it passes
- [x] 3.2 Run `terraform fmt -check` and `terraform validate` on `environments/dev` and `environments/prod` and verify they pass (no HCL changed)
- [x] 3.3 Run `make check` and verify it passes

## Workflow follow-up

- Archive with `openspec archive baseline-notification` to create `openspec/specs/notification/spec.md`.
