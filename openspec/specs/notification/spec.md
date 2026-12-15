# notification Specification

## Purpose

Failures of warehouse processes in account `115253169271` reach the team in Slack, one channel per
environment, without anyone watching the AWS console. An alert that cannot be delivered is kept,
and its loss is itself alerted.

## Requirements

### Requirement: One alert path per environment
Each environment (`dev`, `prod`) SHALL have its own rules, publisher role, dead-letter queue and
Slack topic, deployed from its own root, `infra/shared/notification/environments/<env>`. All of
them SHALL live in the warehouse account `115253169271`, `ap-southeast-2`, except the Slack topic.

| Env  | Slack topic account | Slack channel   |
| ---- | ------------------- | --------------- |
| dev  | `843407916570`      | `#alerts-dev`   |
| prod | `472057503814`      | `#alerts-prod`  |

#### Scenario: A dev failure
- **WHEN** a dev process fails
- **THEN** the alert goes to `#alerts-dev` only, through dev's rule, role and topic

### Requirement: Rules are named by environment and can be disabled
Each rule SHALL be an EventBridge rule on the account's default event bus named
`orcahouse-notify-<env>-<key>`, where `<key>` identifies what it watches (e.g. `glue-job-failure`,
`dms-<identifier>`). A rule key listed in the root's `disabled_notification_rules` SHALL be
deployed `DISABLED`; a key that is not a rule in that environment SHALL fail the plan.

#### Scenario: Mute a rule for a maintenance window
- **WHEN** prod is applied with `disabled_notification_rules = ["glue-job-failure"]`
- **THEN** `orcahouse-notify-prod-glue-job-failure` exists but is disabled, and every other rule is enabled

#### Scenario: Unknown key
- **WHEN** a root is planned with a disabled rule key that is not one of its rules
- **THEN** the plan fails and lists the valid keys

### Requirement: Glue job failures are alerted
In each environment, a run of a Glue job whose name starts with `orcaglue-<env>-` that ends
`FAILED` or `TIMEOUT` SHALL be alerted (`glue-job-failure`). A run that ends `STOPPED`, a manual
cancel, SHALL NOT be alerted. The message SHALL link to the job run.

#### Scenario: Job times out
- **WHEN** Glue job `orcaglue-dev-example` ends `TIMEOUT`
- **THEN** `#alerts-dev` gets "Glue job TIMEOUT: orcaglue-dev-example" with its run ID and a link to the run

#### Scenario: Job cancelled
- **WHEN** a run of `orcaglue-prod-example` is stopped by hand
- **THEN** no alert is sent

### Requirement: Crawler failures are alerted for listed crawlers
In each environment, a listed crawler whose run ends `Failed` SHALL be alerted (`crawler-failed`),
and so SHALL a failed scheduled start of a listed crawler (`crawler-start-failed`). Crawlers are
listed by exact name. An environment with no listed crawler SHALL have neither rule.

#### Scenario: Listed crawler fails
- **WHEN** listed crawler `orcabus-db-crawler-example` ends `Failed`
- **THEN** `#alerts-prod` gets "Glue crawler Failed: orcabus-db-crawler-example" with a link to the crawler

#### Scenario: Unlisted crawler fails
- **WHEN** a crawler that is not in the environment's list fails
- **THEN** no alert is sent

### Requirement: Watched crawlers per environment
Dev SHALL watch its mart crawler, `orcavault-db-dev-mart-crawler`. Prod SHALL watch the OrcaBus
CDC crawlers `orcabus-db-crawler-<database>` for `case-manager`, `filemanager`,
`metadata-manager`, `sequence-run-manager` and `workflow-manager`.

#### Scenario: Prod CDC crawler
- **WHEN** `orcabus-db-crawler-filemanager` fails
- **THEN** it is alerted in `#alerts-prod`

#### Scenario: Prod mart crawler
- **WHEN** the prod mart crawler fails, which is not deployed and not listed
- **THEN** no alert is sent

### Requirement: DMS failures are alerted in prod
In prod, a `Failure` or `LowStorage` event of the OrcaBus DMS replication instance
`orcabus-db-replication-instance`, or of one of the replication tasks
`orcabus-db-task-<database>` (the five databases listed for the prod crawlers), SHALL be alerted.
Each instance or task SHALL have its own rule, `dms-<identifier>`, matched by its current ARN. Dev
SHALL have no DMS rules, because DMS runs only in prod.

#### Scenario: Task fails
- **WHEN** replication task `orcabus-db-task-example` reports a `Failure` event
- **THEN** `#alerts-prod` gets "DMS Failure: orcabus-db-task-example" with the event type and a link to the resource

#### Scenario: Task replaced
- **WHEN** a watched DMS task is replaced and gets a new ARN, and prod has not been re-applied
- **THEN** that task's events are not alerted until prod is applied again

### Requirement: OrcaVault run events are matched per environment
Each environment SHALL alert on the `OrcaVaultRunFinished` event (source `orcahouse.orcavault`)
that `infra/workload/orcavault-run` sends (its README, "The run event", defines the fields). It
SHALL match only events whose `detail.environment` is its own, because both environments send to
the same default bus.

#### Scenario: Other environment's run
- **WHEN** a prod run fails
- **THEN** only prod's `orcavault-run-failed` rule matches, and `#alerts-dev` gets nothing

### Requirement: OrcaVault run outcomes are alerted
A run SHALL be alerted by `orcavault-run-failed` when its `outcome` is `failed`, by
`orcavault-run-warned` when it is `warned` (models applied, warn-severity tests failed), and by
`orcavault-run-error` when it is `error` or `skipped`. Any run whose `crawlIncomplete` is not
empty SHALL also be alerted by `orcavault-run-crawl-incomplete`. A `succeeded` run with an empty
`crawlIncomplete` SHALL NOT be alerted.

#### Scenario: Run failed
- **WHEN** a prod run ends `failed` with `failedNodes` `unique_example_hk`
- **THEN** `#alerts-prod` gets "OrcaVault dbt run failed" with model and test counts, `unique_example_hk`, and logs and execution links

#### Scenario: Run warned
- **WHEN** a dev run ends with `outcome` `warned` and `warnedNodes` `accepted_values_example`
- **THEN** `#alerts-dev` gets a warning "OrcaVault dbt run warned" listing `accepted_values_example`

#### Scenario: Run skipped
- **WHEN** a run ends `skipped` because an earlier run was still going
- **THEN** an "OrcaVault dbt run skipped" alert gives the `error` reason and the execution link

#### Scenario: Run succeeded
- **WHEN** a run ends `succeeded` with an empty `crawlIncomplete`
- **THEN** no alert is sent

#### Scenario: Succeeded but read stale CDC
- **WHEN** a run ends `succeeded` with `crawlIncomplete` `orcabus-db-crawler-example (still running)`
- **THEN** one "OrcaVault run read stale CDC" alert is sent, and no outcome alert

### Requirement: Warehouse alarms are forwarded
In each environment, a CloudWatch alarm whose name starts with `orcahouse-notify-<env>-` or
`orcavault-run-<env>-` SHALL be alerted when it enters `ALARM` (`alarm-firing`) and when it
returns from `ALARM` to `OK` (`alarm-resolved`). An alarm that reaches `OK` from any other state
SHALL NOT be alerted. The alarm's description SHALL be the message body, so it MUST contain no
double quotes, and SHALL use the two characters `\n` for a line break. These alarms need no alarm
actions of their own.

#### Scenario: Alarm fires and resolves
- **WHEN** alarm `orcavault-run-dev-example` enters `ALARM`, then returns to `OK`
- **THEN** `#alerts-dev` gets an "Alarm" message, then a "Resolved" message, each with the alarm's description and state

#### Scenario: New alarm
- **WHEN** a new alarm goes from `INSUFFICIENT_DATA` to `OK`
- **THEN** no message is sent

### Requirement: Messages use the Amazon Q custom format
Each alert SHALL be an Amazon Q Developer custom notification (`version` `1.0`, `source` `custom`,
`client-markdown`). Its title SHALL carry the environment as `[<env>]`, and its body the account
name and ID, the region and the event time in UTC. It SHALL give a console link in `nextSteps`,
and `OrcaHouse` and the environment in `keywords`.

#### Scenario: Any alert
- **WHEN** any rule sends an alert in prod
- **THEN** its title starts with an emoji and `[prod]`, and it has a console or execution link

### Requirement: Messages carry no free text
A message SHALL NOT include free-text event fields such as error messages, because they are
inserted unescaped. The OrcaVault run event is the exception: its `error`, `failedNodes`,
`warnedNodes` and `crawlIncomplete` are written by the run without double quotes or backslashes.

#### Scenario: Glue job error text
- **WHEN** a Glue job fails with an error message that contains double quotes
- **THEN** the alert is delivered without the error message, and links to the run where it can be read

### Requirement: Only this environment's rules can publish
Rules SHALL publish to the Slack topic as the role `orcahouse-notify-<env>-publisher-role`. The
role SHALL trust only EventBridge rules named `orcahouse-notify-<env>-*` in account
`115253169271`, and SHALL allow only `sns:Publish` on its environment's Slack topic. The topic's
own access policy, owned by the topic account, SHALL allow that role
(runbook: `docs/ops/notification-cross-account-topic-policy.md`).

#### Scenario: Rule with another name
- **WHEN** an EventBridge rule not named `orcahouse-notify-dev-*` targets the dev topic with the dev publisher role
- **THEN** it cannot assume the role, and nothing is published

#### Scenario: Topic policy not yet granted
- **WHEN** an environment is deployed before the topic owner adds the role to the topic policy
- **THEN** its alerts are not published and go to the dead-letter queue

### Requirement: Undelivered alerts are kept and alerted
Each rule target SHALL retry delivery for up to 1 hour, then send the event to the SQS queue
`orcahouse-notify-<env>-target-dlq`, encrypted with SSE-SQS and keeping messages for 14 days. Only
this environment's notification rules SHALL be able to send to it. The alarm
`orcahouse-notify-<env>-target-dlq-not-empty` SHALL be in `ALARM` while the queue holds at least
one visible message, and in `OK` when the queue is empty or idle; it is forwarded to Slack like
any other warehouse alarm.

#### Scenario: Delivery fails
- **WHEN** an alert cannot be published for an hour
- **THEN** it is held in the dead-letter queue, and the not-empty alarm posts to the same channel

#### Scenario: Every publish fails
- **WHEN** no publish to the Slack topic succeeds, e.g. the topic policy was removed
- **THEN** the not-empty alarm cannot reach Slack either, and alerts stay in the queue for 14 days

### Requirement: ARNs are published in SSM
Each environment SHALL publish, as `String` SSM parameters, its Slack topic ARN at
`/orcahouse/notification/<env>/slack_topic_arn`, its publisher role ARN at
`/orcahouse/notification/<env>/publisher_role_arn`, and its dead-letter queue ARN at
`/orcahouse/notification/<env>/target_dlq_arn`.

#### Scenario: Discover the topic
- **WHEN** another stack or an operator needs the dev Slack topic ARN
- **THEN** it reads `/orcahouse/notification/dev/slack_topic_arn`
