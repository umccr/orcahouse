# Operations

Runbooks and SOPs: procedures to run the warehouse that go beyond a few commands, or need a
manual or cross-account step. Short day-2 tasks stay in the stack's README.

One file per procedure, named `<prefix>-<task>.md`. The prefix is the stack id (its path under
`infra/<kind>/`, with `/` → `-`) for a one-stack procedure, or the capability name for one that
spans stacks. Each runbook's first line links to its stack, and the stack README's Operating
section links back.

## notification

- [notification-cross-account-topic-policy.md](notification-cross-account-topic-policy.md):
  ask the Slack topic owners to let the publisher roles publish
