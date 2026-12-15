# Design

## Context

This is a baseline. It records behaviour that is already on `main` (see proposal.md, Why), and
the rationale below was recorded after the fact, from the stack's former `ARCHITECTURE.md` notes
and the code comments.

- Affected root: none changes. The behaviour lives in `infra/shared/notification`
  (`environments/dev`, `environments/prod`, `modules/notification-rules`,
  `modules/publisher-role`, `modules/target-dlq`).
- Environments: dev and prod, both in the warehouse account `115253169271`; the Slack topics are
  in accounts `843407916570` (dev) and `472057503814` (prod).
- `stacks.yaml`: no change. No state moves; no resource is replaced or destroyed.
- Docs only: the stack README is restructured, `ARCHITECTURE.md` is removed, and
  `CROSS_ACCOUNT_TOPIC_POLICY.md` moves to `docs/ops/notification-cross-account-topic-policy.md`.

## Goals / Non-Goals

**Goals:**

- Capture which failures reach Slack, the message format and delivery as testable requirements.
- Give the next change (a new watched source, a new run outcome) a spec to modify.
- Pilot one home per kind of stack doc.

**Non-Goals:**

- Any change to rules, roles, queues or alarms.
- Restating the `OrcaVaultRunFinished` event; `infra/workload/orcavault-run` owns it.

## Decisions

None of these meets the bar for a decision record; they are local to this stack.

- **The role trusts rules by name.** The publisher role trusts only rules named
  `orcahouse-notify-<env>-*`, and the DLQ policy accepts only them. The topic owner then grants
  one role per environment, and a new rule needs no change in the topic account.
- **No free text in messages.** EventBridge input transformers insert values unescaped. A quote
  or newline in an error message would break the JSON and Amazon Q would drop the message, so
  messages carry IDs and links, not error text. The OrcaVault run event is the exception: its
  runner writes those fields on one line without double quotes or backslashes, node names are
  dbt identifiers, and the state machine's own errors are fixed strings.
- **Run rules are split by outcome**, so every placeholder in a template is always set (`failed`
  and `warned` always have `logsUrl`; `error` and `skipped` always have `error`), and `warned` can
  be muted on its own. `crawl-incomplete` is separate because it applies to any outcome.
- **Run rules match `detail.environment`**, because dev and prod runs send to the same default
  bus.
- **One rule per DMS resource, matched by ARN.** DMS events carry the ARN, which ends in a
  generated ID, so each ARN is looked up by name and the name is written into its own rule's
  message. A replaced task or instance needs a re-apply of prod.
- **Retry for 1 hour, not the default 24**, so a stuck alert reaches the DLQ alarm the same day.
- **The DLQ alarm has no actions.** It is forwarded by the same `alarm-firing` rule as every
  other warehouse alarm, so there is one path to Slack.
- **Glue `STOPPED` is not alerted**: it is a manual cancel.

## Risks / Trade-offs

- [Single path] If every publish fails, the DLQ alarm cannot reach Slack either → alerts are kept
  for 14 days; listed under Limits in the stack README.
- [Watch lists by hand] A new DMS task or crawler is not watched until it is added to the prod
  root → the cross-stack wiring is to be specified in a later `cdc-ingest` baseline.
- [Crawler event fields] AWS does not document the crawler state-change event; `crawlerName` and
  `state` are assumed.
- [Stale SSM descriptions] The SSM parameter descriptions still say `infra/notification`, the
  path before the move to `infra/shared/`. Cosmetic; left for the next change to this stack.

## Open Questions

- Resolved while writing this baseline: the OrcaGlue cutover is done (the OrcaGlue notify roles
  and their topic policy statements are gone), so the runbook's removal step was dropped.
- `orcavault-db-prod-mart-crawler` is defined but not deployed; prod will watch it once it is.
