Stack: [infra/workload/orcavault-run](../../infra/workload/orcavault-run/README.md)

# OrcaVault run: release a version

`orcavault_release_ref` is the orcavault tag or commit that an environment runs.
Each environment sets it in its `release.auto.tfvars`. It's also the tag of the
image in ECR, and tags are immutable. Prefer to pin a release tag or commit.

A version is built once and then released to dev, then prod. Run the commands from
`infra/workload/orcavault-run`, with an admin session:

1. Set the new ref in `environments/dev/release.auto.tfvars`. For example, this
   gets the latest commit on main:

   ```sh
   git ls-remote https://github.com/umccr/orcavault.git refs/heads/main | cut -f1
   ```

2. Build and push the image, which takes the ref from the dev
   `release.auto.tfvars`:

   ```sh
   REF=$(sed -n 's/^orcavault_release_ref *= *"\([^"]*\)".*/\1/p' environments/dev/release.auto.tfvars)
   REPO=$(terraform -chdir=account-wide output -raw ecr_repository_url)
   aws ecr get-login-password | docker login --username AWS --password-stdin "${REPO%%/*}"
   docker buildx build --platform linux/arm64 --provenance=false --build-arg "ORCAVAULT_REF=$REF" -t "$REPO:$REF" --push docker/
   ```

   The image makes orcavault at that ref with the dbt version specified, and the
   runner from `docker/runner` with the versions in its `uv.lock`. The build
   runs `dbt deps` and `dbt parse`, so a ref that doesn't parse fails at the
   build step.

3. Apply using the published ref from `release.auto.tfvars`:

   ```sh
   terraform -chdir=environments/dev init
   terraform -chdir=environments/dev apply
   ```

4. If the ref changes orcavault's `macros/procedures/`, redeploy the procedure
   before the next run, as its owner, from orcavault at that ref:

   ```sh
   dbt run-operation deploy_unload_schema
   ```

   Or run the macro's `CREATE OR REPLACE PROCEDURE` and `GRANT` in Query Editor
   v2, connected to `orcavault` as a Federated user with the owner's role.

5. Repeat steps 1 to 4 for prod. The image is shared between dev and prod, so if
   the `release.auto.tfvars` ref is the same for both, you only need to build it
   once.

Commit each change to a `release.auto.tfvars`, so that the files consistently
document what each environment runs.
