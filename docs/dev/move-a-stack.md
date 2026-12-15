# Move a stack

A root's backend key follows its path under `infra/`
([state key convention](../architecture/structure.md#state-key-convention)). So moving or
renaming a root means moving its state too.

Moving state is a design warning (see "During implementation" in
[AGENTS.md](../../AGENTS.md#during-implementation)). Agree it with a maintainer first. You need
an admin SSO session.

Move one root at a time: dev before prod, and service stacks before the workload and shared
stacks that use them.

1. At the old location, `terraform plan` shows no changes.
2. `git mv` the root, update `key` in its `backend "s3"` block, and `rm -rf .terraform/`.
3. `terraform init -migrate-state`, and answer `yes` to copy the state to the new key.
4. `terraform plan` shows no changes.

Then update the root's `path` in [stacks.yaml](../../stacks.yaml), fix any README `cd infra/...`
instructions and Makefile/CI paths, and run `make test-catalog`.

The stack id changes with the path ([stack docs](stack-docs.md#names)), so also rename the stack's
`docs/ops/<stack-id>-*.md` runbooks, and update their entries in
[docs/ops/README.md](../ops/README.md) and the links to them.

Leave the old key's objects in S3 until every move is done. The bucket is versioned. Delete them
as a separate, reviewed step.
