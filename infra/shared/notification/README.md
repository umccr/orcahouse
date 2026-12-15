# Notification

Sends failures of OrcaHouse warehouse processes in account `115253169271` to Slack: failed Glue
jobs, Glue crawlers, DMS tasks and OrcaVault runs, and warehouse alarms. What fires, the message
format and delivery are specified in [openspec/specs/notification](../../../openspec/specs/notification/spec.md).

```text
┌─ Warehouse account 115253169271 (ap-southeast-2) ──────────────────────┐
│   Glue jobs     Glue crawlers     DMS tasks       CloudWatch alarms    │
│       │               │               │                   │            │
│       └───────────────┴───────┬───────┴───────────────────┘            │
│                               │ state-change events                    │
│                               ▼                                        │
│                 EventBridge default event bus                          │
│                               │                                        │
│                               ▼                                        │
│                Rules orcahouse-notify-<env>-*                          │
│     match a failure, reshape it into an Amazon Q message               │
│                │                                 │                     │
│                │ as the publisher role           │ if delivery fails   │
│                │                                 ▼                     │
│                │                       SQS dead-letter queue           │
│                │                                 │                     │
│                │                                 ▼                     │
│                │                  alarm ...-target-dlq-not-empty       │
│                │                  (a CloudWatch alarm: forwarded       │
│                │                  to Slack like any other alert)       │
└────────────────┼───────────────────────────────────────────────────────┘
                 │ sns:Publish (cross-account)
                 ▼
┌─ Slack topic account: dev 843407916570, prod 472057503814 ─┐
│   SNS AwsChatBotTopic-alerts  ──►  Amazon Q Developer      │
└────────────────────────────────────────┬───────────────────┘
                                         ▼
                                Slack #alerts-<env>
```

## Roots

| Root | Slack channel | Watches |
| ---- | ------------- | ------- |
| `environments/dev`  | `#alerts-dev`  | `orcaglue-dev-*` Glue jobs, crawler `orcavault-db-dev-mart-crawler`, `orcavault-run` dev runs and alarms |
| `environments/prod` | `#alerts-prod` | `orcaglue-prod-*` Glue jobs, `orcabus-db` DMS instance and tasks, `orcabus-db-crawler-*` crawlers, `orcavault-run` prod runs and alarms |

Watched crawlers and DMS resources are listed in each root's `main.tf`. Each root uses three
modules: `publisher-role` (IAM role that publishes to the Slack topic, SSM parameters),
`target-dlq` (dead-letter queue, its policy and alarm) and `notification-rules` (EventBridge
rules and Slack targets, one file per source).

## Deploy

```bash
export AWS_PROFILE=unimelb-warehouse-prod-admin
aws sso login

cd environments/<env>
terraform init
terraform plan
terraform apply
```

For the first deployment of an environment, after the apply, ask the Slack topic owner to add
the publisher role to the topic policy:
[docs/ops/notification-cross-account-topic-policy.md](../../../docs/ops/notification-cross-account-topic-policy.md).
Then test the path as below.

## Operating

- **Test the path to Slack.** An alarm message should appear in `#alerts-<env>`, then a
  "Resolved" message about 5 minutes later:

  ```bash
  aws cloudwatch set-alarm-state --alarm-name orcahouse-notify-<env>-target-dlq-not-empty \
    --state-value ALARM --state-reason "Deployment test"
  ```

- **Mute a rule** (maintenance window): apply with
  `-var='disabled_notification_rules=["<key>"]'`; keys are in the `notification_rule_names`
  output.
- **Add an OrcaBus database** (five stacks, this is step 5):
  [docs/ops/cdc-ingest-add-source.md](../../../docs/ops/cdc-ingest-add-source.md).
- **DMS task or instance replaced**: re-apply prod, since its rule matches the old ARN.
- **Alerts in the dead-letter queue**: check the `ERROR_CODE` and `RULE_ARN` message attributes,
  fix the cause, then purge the queue.

## Limits

- If every publish to the Slack topic fails, the DLQ alarm cannot reach Slack either.
  Undelivered alerts stay in the DLQ for 14 days.
- Alarm descriptions are inserted into the message unescaped: no double quotes, and `\n` for a
  line break.
- Messages never include error text, except the OrcaVault run event's sanitised fields; follow
  the console link for the error.
