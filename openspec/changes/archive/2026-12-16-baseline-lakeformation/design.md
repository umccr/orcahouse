# Design

## Context

This is a baseline. It records access that is already on `main` (see proposal.md, Why). The
rationale below was recorded after the fact, from the code comments and the PRs.

- Affected roots: none change. `infra/service/lakeformation/environments/warehouse` (warehouse
  account `115253169271`, state in the warehouse state bucket) and `environments/umccr-prod`
  (UMCCR prod account `472057503814`, state in `umccr-terraform-states`, the catalog's one
  `state_key` exception).
- `stacks.yaml`: no change. No state moves; no grant, share or location is replaced or destroyed.
- Downstream: every reader of the data lake: dbt developers, the Redshift workgroups, Aurora
  analytics, and the UMCCR prod account's operators and data explorers.

## Goals / Non-Goals

**Goals:**

- State who can read or change which database, so a grant change is a reviewed spec delta.

**Non-Goals:**

- Any change to grants, shares or locations.
- Grants a stack makes to its own role (crawlers, the OrcaVault run's task); those are in
  `cdc-ingest` and `orcavault-run`.
- Row, column or cell filters and LF-Tags: not used today.

## Decisions

- **Lake Formation only mode.** The data lake settings leave out the default
  `IAMAllowedPrincipals` permissions, so a database or table is reachable only through explicit
  grants, not through any role's broad IAM or Glue permissions.
- **Grants by database, with table wildcards.** One grant per role and database covers every
  table, current and future, so a new dbt model needs no new grant.
- **SSO roles found by name pattern**, so a recreated permission set's new role suffix needs no
  code change.
- **Share through RAM with grant option, then resource links.** The consumer account gets the
  databases with grant option and grants its own roles; its resource links are aliases, so they
  can be recreated without touching warehouse data.
- **Only the prod mart and the OncoVault dev mart are shared.** OncoVault is still in dev; the
  code marks moving its share to the prod mart as a FIXME.

## Risks / Trade-offs

- [Broad developer access] The PowerUser can create, alter and drop in every warehouse database,
  CDC and prod mart included → by design for dbt development; the CDC is rebuilt from the
  landing zone if needed. A narrower role is a future change to this spec.
- [Hand-kept database list] A new Glue database gets no grants until it is added → listed in the
  `cdc-ingest` add-source runbook (step 3).
- [Provider drift] The consumer's database grants ignore changes to `permissions`, working around
  a provider bug that reports them as `ALL`.
- [Consumer state] The umccr-prod root keeps its state in the UMCCR account until that account
  moves to the UniMelb tenancy (FIXME in its backend block).

## Open Questions

None.
