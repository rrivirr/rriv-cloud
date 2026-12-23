# Migrating existing infrastructure to the five-layer structure

This runbook is for an existing `rriv-cloud` environment that was created with
the pre-restructure layout (one `02-tf/environments/<env>` Terraform root and
the `01-helm` Helm tree). It moves Terraform state into the new per-stack
states, reuses the existing cloud/Vault/Keycloak/OpenFGA resources, and avoids
destroying or recreating data-bearing resources.

> **Important:** Terraform `state mv` only changes where resources are tracked.
> It does not create, import, or destroy cloud resources. The goal is a clean
> plan in every new stack with no replacements, especially for DOKS clusters,
> Postgres, Vault storage/secrets, and random passwords.

## Migration helper

The state move helper is `scripts/migrate-existing-state.py`:

- Reads a **locally pulled** old state file.
- Maps old module/resource addresses into the new per-stack state files.
- Removes the obsolete `module.<env>_helm_setup` state entries.
- Supports a dry run (default) and `--apply`.
- Does not call `terraform init`, `plan`, `apply`, or `state push`.
- Works for `dev`, `staging`, `prod` with `--env`, and for the old management
  root with `--management`.

The helper is intentionally conservative: unknown addresses cause it to stop
before changing anything.

## Prerequisites

### Tooling

- Terraform `>= 1.12.1`
- Helm `3.x` and Helmfile (v1.9+ is recommended; Helmfile v1.9 requires
  environments and releases to be separate YAML documents, already fixed in
  this repo)
- `kubectl`, `doctl`, AWS CLI/credentials, `jq`
- Spaces access key/secret for each env bucket and `rriv-cloud-management`

### Files

- `envs/<env>.tfvars` for `dev`/`staging`/`prod`
- Out-of-repo `../rriv-cloud-secrets/secrets-<env>.tfvars`
- `envs/backend-<env>.hcl` for each env bucket
- `envs/backend-management.hcl` for `rriv-cloud-management`
- Vault 1-hour `terraform-admin` token (or root token in Proton Pass to issue
  one with `2-security-services/scripts/vault-token.sh <env>`)

### Access and safety

- DigitalOcean tokens with access to each env account (and read access for the
  management stack's LB-IP lookup)
- AWS credentials/SSO for the relevant account(s)
- Kubernetes contexts for the Vault and rriv clusters
- Permission to read/write Spaces Terraform states

Before starting:

1. **Freeze automation** that could apply the old or new roots (GitHub Actions,
   Helm auto-sync, other operators).
2. Announce a maintenance window for the env.
3. Back up data:
   - Terraform state (all old state files, including management)
   - Postgres: DO managed database backup/snapshot or `pg_dump` of `rriv-app`,
     `keycloak`, `chirpstack`, `openfga`
   - Vault: `vault operator raft snapshot save` if practical
   - DOKS/PVC snapshots or a documented recovery point
   - Record current `terraform output -json` from the old env root and save it
     securely; this is the reference for comparing outputs after migration
   - Record Helm release names/namespaces/revisions (`helm list -A`)
4. Check the old env root plan is clean (`terraform plan` in the old checkout)
   before any code change. Investigate existing drift first.
5. Ensure all new stack backend state keys are empty. If a stack key already
   has state, stop and reconcile/backup it before migrating that stack.

## Step 1 — Pull and back up the old state

Use the **old code checkout** (pre-restructure commit) or the old env backend
config to pull the old states to a secure local directory, e.g.
`/tmp/rriv-migration/<env>/`:

```bash
# Example for one env; run for dev, staging, prod
cd 02-tf/environments/<env>
terraform init -backend-config=backend-<env>.hcl
terraform state pull > /tmp/rriv-migration/<env>/backend.tfstate
terraform output -json > /tmp/rriv-migration/<env>/old-outputs.json
```

For the management environment:

```bash
cd 02-tf/environments/management
terraform init
terraform state pull > /tmp/rriv-migration/management/backend.tfstate
```

Store these copies in a secure location outside the repo. The helper also
writes a timestamped backup before applying moves.

## Step 2 — Dry-run the state moves

Check out the new five-layer code. From the repository root:

```bash
./scripts/migrate-existing-state.py \
  --env <dev|staging|prod> \
  --old-state /tmp/rriv-migration/<env>/backend.tfstate \
  --out-dir /tmp/rriv-migration/<env>/states
```

Review the printed mapping. Expected state files:

| Target state file | Contents moved from old env root |
|---|---|
| `1-security-foundation.tfstate` | VPC, Vault IAM/KMS + DO API key secrets, Vault DOKS cluster |
| `1-vault-prereqs.tfstate` | `vault-cluster-secrets` module (namespaces are imported separately) |
| `3-cloud-infra-do.tfstate` | Postgres + rriv DOKS cluster |
| `3-cloud-infra-aws.tfstate` | Keycloak bootstrap creds + GitHub Actions IAM (dev/staging; prod has none) |
| `5-vault-policies.tfstate` | All Vault policies except `firmware-signing` |
| `5-vault-identities.tfstate` | `userpass` backend, users/entities, password resources |
| `5-vault-github-actions.tfstate` | prod firmware-signing JWT auth/policy/role |
| `5-vault-kubernetes-auth.tfstate` | Vault Kubernetes auth backend/config/roles + `rriv-cluster-secrets` |
| `5-vault-kv-secrets.tfstate` | KV mount and KV secret resources |
| `5-keycloak-config.tfstate` | Keycloak realm/clients/headscale client |
| `5-openfga-config.tfstate` | OpenFGA store (dev/prod; staging had none) |

The old `module.<env>_helm_setup` entries are removed from the old state; Helm
operators are now installed by the Layer 2/Layer 4 Helm phases.

For the old management state:

```bash
./scripts/migrate-existing-state.py \
  --management \
  --old-state /tmp/rriv-migration/management/backend.tfstate \
  --out-dir /tmp/rriv-migration/management/states
```

It produces `management-dns.tfstate` and `management-headscale.tfstate`.

## Step 3 — Apply the local state moves

Run the same command with `--apply`:

```bash
./scripts/migrate-existing-state.py \
  --env <dev|staging|prod> \
  --old-state /tmp/rriv-migration/<env>/backend.tfstate \
  --out-dir /tmp/rriv-migration/<env>/states \
  --apply
```

The helper backs up the old state, runs `terraform state mv` / `state rm` on
the local files, verifies that the old state has no resources left, and checks
that every target address exists in the target state files.

`terraform state mv` may leave `*.backup` files alongside target states; keep
them with the migration backups.

Repeat `--management --apply` for the management state.

## Step 4 — Initialize and push each new stack state

For each target stack, initialize its backend with the env backend file and the
stack key, then push the migrated local state file. Example:

```bash
# Layer 1a
cd 1-security-infra/1a-security-foundation
terraform init \
  -backend-config=../../envs/backend-<env>.hcl \
  -backend-config=key=1-security-foundation.tfstate
terraform state push /tmp/rriv-migration/<env>/states/1-security-foundation.tfstate

# Layer 1b
cd ../1b-vault-prereqs
terraform init \
  -backend-config=../../envs/backend-<env>.hcl \
  -backend-config=key=1-vault-prereqs.tfstate
terraform state push /tmp/rriv-migration/<env>/states/1-vault-prereqs.tfstate

# Layer 3
cd ../../3-cloud-infra/do
terraform init \
  -backend-config=../../envs/backend-<env>.hcl \
  -backend-config=key=3-cloud-infra-do.tfstate
terraform state push /tmp/rriv-migration/<env>/states/3-cloud-infra-do.tfstate

cd ../aws
terraform init \
  -backend-config=../../envs/backend-<env>.hcl \
  -backend-config=key=3-cloud-infra-aws.tfstate
terraform state push /tmp/rriv-migration/<env>/states/3-cloud-infra-aws.tfstate

# Layer 5
cd ../../5-service-configuration
while read -r stack key; do
  echo "== $stack =="
  (
    cd "$stack"
    terraform init \
      -backend-config=../../envs/backend-<env>.hcl \
      -backend-config="key=$key"
    terraform state push "/tmp/rriv-migration/<env>/states/$key"
  ) || break
done <<'EOF'
vault-policies 5-vault-policies.tfstate
vault-identities 5-vault-identities.tfstate
vault-github-actions 5-vault-github-actions.tfstate
vault-kubernetes-auth 5-vault-kubernetes-auth.tfstate
vault-kv-secrets 5-vault-kv-secrets.tfstate
keycloak-config 5-keycloak-config.tfstate
openfga-config 5-openfga-config.tfstate
EOF
```

Layer 5 state keys are:

| Stack directory | State key |
|---|---|
| `vault-policies` | `5-vault-policies.tfstate` |
| `vault-identities` | `5-vault-identities.tfstate` |
| `vault-github-actions` | `5-vault-github-actions.tfstate` |
| `vault-kubernetes-auth` | `5-vault-kubernetes-auth.tfstate` |
| `vault-kv-secrets` | `5-vault-kv-secrets.tfstate` |
| `keycloak-config` | `5-keycloak-config.tfstate` |
| `openfga-config` | `5-openfga-config.tfstate` |

Management:

```bash
cd 02-tf/environments/management/dns
terraform init \
  -backend-config=../../../../envs/backend-management.hcl \
  -backend-config=key=management-dns.tfstate
terraform state push /tmp/rriv-migration/management/states/management-dns.tfstate

cd ../headscale
terraform init \
  -backend-config=../../../../envs/backend-management.hcl \
  -backend-config=key=management-headscale.tfstate
terraform state push /tmp/rriv-migration/management/states/management-headscale.tfstate
```

If `state push` reports a lineage conflict, **stop** and verify the target
bucket/key was empty and the backup is intact. Do not force-push without
confirming the remote state is safe to overwrite.

The old `backend.tfstate` objects are retained in each bucket until retired.

## Step 5 — Import existing namespaces into Layer 1b

Layer 1b now owns the `vault` and `cert-manager` namespaces. Existing clusters
already have them, so import them once into the 1b state rather than creating
new ones:

```bash
cd 1-security-infra/1b-vault-prereqs
terraform init \
  -backend-config=../../envs/backend-<env>.hcl \
  -backend-config=key=1-vault-prereqs.tfstate
terraform import kubernetes_namespace_v1.vault vault
terraform import kubernetes_namespace_v1.cert_manager cert-manager
```

Check `terraform state list` first; if an address is already present, do not
import it again. The K8s secrets moved from the old root should already be in
the 1b state.

## Step 6 — Plan and verify before applying

Plan every new stack with its env/secrets var files. Treat replacements or
destroys of stateful resources as a stop condition.

```bash
# From each stack directory
terraform plan \
  -var-file=<path>/envs/<env>.tfvars \
  -var-file=<path>/../rriv-cloud-secrets/secrets-<env>.tfvars \
  -out=/tmp/rriv-migration/<env>/plan-<stack>.tfplan
```

Review each plan for:

- `must be replaced` / `destroy` on DOKS clusters, Postgres, secrets, Vault
  mounts/KV secrets, random passwords, or PVCs — stop and investigate
- No changes in Vault policies/identities/KV secrets/Kubernetes auth roles (or
  only expected benign provider-normalization changes)
- No changes in Keycloak/OpenFGA/managed cloud resources
- Expected state changes only where a new resource was intentionally added
  after the old structure (for example, namespace resources being imported)

Do not run a blanket `terraform apply` across stacks until each plan is clean.
Some provider normalization (e.g. DigitalOcean provider upgrade from 2.47 to
2.53 in prod) may show benign diffs; confirm that no resource is replaced before
applying it.

### Helm / Vault / Keycloak considerations

- Helm release names and namespaces did not change; the old `01-helm` releases
  and new `2-security-services` / `4-services` releases refer to the same Helm
  releases in the clusters.
- Run `helmfile -e <env> diff` in `2-security-services` and `4-services` and
  confirm no release renames/uninstalls. Do not run `helmfile apply` with
  `--wait` for Layer 4; see `docs/layer-4-5-vault-dependency.md`.
- Do **not** re-run `vault operator init` on an existing Vault. Layer 2's init
  Job is idempotent and skips initialization if Vault is already initialized.
  Use `2-security-services/scripts/vault-token.sh <env>` to issue a fresh
  token when needed.
- Do not modify existing Vault secrets unnecessarily; KV secret resources use
  `ignore_changes` on `data_json` so data is preserved. After migration verify
  `vault kv get secret/keycloak-db-creds` and other secrets match the pre-move
  values.
- `keycloak-config` now receives SMTP credentials from
  `keycloak_smtp_username`/`keycloak_smtp_password` in `secrets-<env>.tfvars`.
  Copy the current values from Vault `secret/keycloak-smtp-creds` before
  planning Keycloak to avoid changing SMTP settings.
- Verify Keycloak realm data and OpenFGA stores in their backing databases;
  state moves do not touch the databases. For OpenFGA config, start the
  localhost port-forward to the existing `rriv-openfga` service.
- Management DNS/Headscale state moves do not recreate droplets or DNS records;
  confirm the old `backend.tfstate` and new states show the same resources.

## Step 7 — Post-migration verification

Run these checks for every env after pushing/planning (and again after any
expected applies):

1. `terraform state list` in each new stack matches expected resources; the old
   legacy env root has no resources (outputs only).
2. Compare old recorded outputs (`old-outputs.json`) with the legacy wrapper
   outputs after state push:
   ```bash
   cd 02-tf/environments/<env>
   terraform output -json > /tmp/rriv-migration/<env>/new-outputs.json
   jq -S . /tmp/rriv-migration/<env>/old-outputs.json > /tmp/old.json
   jq -S . /tmp/rriv-migration/<env>/new-outputs.json > /tmp/new.json
   diff -u /tmp/old.json /tmp/new.json
   ```
   Sensitive values may be redacted/handled per Terraform output behavior;
   verify key IDs/passwords through `terraform output -raw` where needed.
3. Confirm DOKS cluster IDs, Postgres cluster/host/port, AWS secret ARNs,
   Vault mount/secrets, random password values (e.g. user password outputs),
   Keycloak client secrets, and OpenFGA store ID are unchanged.
4. Check data directly:
   - Postgres: connect and count rows / check application queries
   - Vault: `vault status`, `vault secrets list`, read key secrets
   - Keycloak: admin login, realm and client list, existing users
   - OpenFGA: list stores/tuples
   - Kubernetes: pods/certs/Helm releases ready; Vault pods unchanged; no PVC
     replacement
5. Run `terraform plan` again in every stack after the migration changes; it
   should be clean (or only planned intentional differences).
6. Keep old backups and old `backend.tfstate` objects until the environment has
   run cleanly for a defined soak period.

## Rollback

- **Before any apply:** state moves only affect local state files. If the
  verification fails, discard the generated new state files and leave the cloud
  unchanged; restore the old state if you already pushed.
- **After a state push or a partial apply:**
  1. Stop all applies/automation.
  2. Keep the pre-migration state backups and any `terraform state` backups.
  3. If no resource was changed, restore the old state objects/backups.
  4. If a cloud resource was changed or replaced unexpectedly, use the data
     backups/snapshots (Postgres/Vault/PVC) and restore state from the recorded
     backups; do not delete new resources until the restore plan is reviewed.
- **Old code:** keep the pre-restructure commit/hash available so the old
  Terraform roots can be restored if needed. Because the old env root state is
  retained, rollback is mostly state/config restoration, not cloud resource
  recreation.

## Per-env rollout order

Use the same procedure one environment at a time:

1. **dev** — rehearse and verify the full migration and run application checks.
2. **staging** — repeat after dev is clean.
3. **prod** — schedule a change window; repeat with extra backups and a
   reviewer for every plan (especially Vault, Postgres, DOKS).
4. **management** — migrate DNS/Headscale after the environment stacks, or
   independently if only management changes are needed.

## State migration rehearsal performed locally

Because this workstation has no cloud credentials, the actual cloud "initial
setup" and real state migration were not run here. The migration helper was
rehearsed with a synthetic old monolithic state containing resources from every
mapping category:

- Dry run produced the expected split across all 11 env target state files.
- `--apply` moved every test resource, removed `helm_setup`, left the old state
  with no resources, and verified every target address exists.
- A synthetic Vault password value (`random_password` result) was checked to
  remain identical after the move.
- The same test passed for the management split (`management-dns.tfstate` and
  `management-headscale.tfstate`).

Terraform init/validate, Helmfile template checks, and the local Vault/Postgres/
Keycloak/OpenFGA sandbox checks are documented in `docs/restructuring.md` and
the sandbox README under `local/rriv-cloud-sandbox/`.
