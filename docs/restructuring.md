# Cloud infrastructure restructuring

This document describes the reorganization of `rriv-cloud` from one Terraform
environment per env and one combined Helm root into five ordered layers plus
separate management and environment-output roots.

## Before

- **Terraform:** `02-tf/environments/{dev,staging,prod}/` each contained the
  Vault infrastructure, Vault configuration, Postgres, both Kubernetes clusters,
  Keycloak configuration, and OpenFGA configuration in one root/state.
- **Terraform state:** each env had one `backend.tfstate` containing everything.
- **Helm:** `01-helm/` contained both the Vault cluster and rriv cluster releases
  in one Helmfile tree.
- **Vault init:** manual `vault operator init` / `vault-kubernetes.sh` flow.
- **Management:** `02-tf/environments/management/` combined DNS/load-balancer
  lookup and Headscale VPN in one root.

## After

### Five-layer layout

| Layer | Folder | Tool | Key contents / state keys |
|---|---|---|---|
| 1 — security infra | `1-security-infra/` | Terraform | `1a-security-foundation` (`1-security-foundation.tfstate`): shared VPC, Vault AWS IAM/KMS, DO API key secrets, Vault DOKS cluster. `1b-vault-prereqs` (`1-vault-prereqs.tfstate`): `vault`/`cert-manager` namespaces and Vault K8s secrets. |
| 2 — security services | `2-security-services/` | Helmfile + bootstrap scripts | Vault cluster Helm releases (`metrics-server`, `cert-manager`, `vault-external-secrets`, `rriv-vault`, `vault-secrets-operator`), plus the idempotent Vault init Job/token scripts. |
| 3 — cloud infra | `3-cloud-infra/` | Terraform | `do/` (`3-cloud-infra-do.tfstate`) for Postgres + rriv DOKS cluster; `aws/` (`3-cloud-infra-aws.tfstate`) for Keycloak bootstrap creds + GitHub Actions IAM. Both read only Layer 1a state. |
| 4 — services | `4-services/` | Helmfile | All rriv-cluster Helm releases: `cert-manager`, `metrics-server`, `rriv-external-secrets`, `vault-agent-injector`, `rriv-external-vault-connect`, `rriv-ingress-nginx`, `rriv-network`, `rriv-keycloak`, `rriv-chirpstack`, `rriv-openfga`. |
| 5 — service configuration | `5-service-configuration/` | Terraform | `vault-policies`, `vault-identities`, `vault-github-actions`, `vault-kubernetes-auth`, `vault-kv-secrets`, `keycloak-config`, `openfga-config` (state keys listed below). |

`00-tf-bootstrap` remains the pre-layer AWS bootstrap.

### Layer 2: Vault Helm and bootstrap

- Vault cluster chart moved from `01-helm/charts/vault/` to
  `2-security-services/charts/vault/`.
- Vault Helmfile is standalone at `2-security-services/helmfile.yaml.gotmpl`
  with `environments/{dev,staging,prod}.yaml`.
- The old `02-tf/modules/helm` (`helm_setup`) module was removed; Helm operators
  are installed by the layer Helmfiles instead.
- `2-security-services/scripts/vault-bootstrap.sh` runs
  `k8s/vault-init-job.yaml`:
  - initializes Vault once via `vault operator init` and waits for AWS KMS
    auto-unseal,
  - prints recovery keys and initial root token for Proton Pass,
  - creates the `terraform-admin` policy and a 1-hour `terraform-admin` token,
  - offers to delete the Job/pod logs after saving secrets.
- `vault-token.sh` replaced the old root `vault-kubernetes.sh` for issuing fresh
  1-hour tokens using the root token from Proton Pass.
- No root/recovery keys or Terraform token are persisted in AWS or Kubernetes;
  the Job logs are temporary and deleted after the operator saves them.
- The obsolete Vault Kubernetes auth role `terraform` was removed.

### Layer 3: provider split

- `3-cloud-infra/do/` configures only the DigitalOcean provider and owns
  Postgres + the rriv DOKS cluster.
- `3-cloud-infra/aws/` configures only the AWS provider and owns Keycloak
  bootstrap credentials + GitHub Actions OIDC IAM.
- Both use `02-tf/modules/remote-state/security-foundation`, which reads only
  `1-security-foundation.tfstate` (not Layer 1b).
- Old monolithic `3-cloud-infra/{main,outputs,providers,variables}.tf` and
  `remote-state/cloud-infra` were removed.
- GitHub Actions is enabled by `enable_github_actions` in `envs/<env>.tfvars`
  (`true` dev/staging, `false` prod).

### Layer 4: rriv services Helm

- `01-helm/` was removed; its rriv charts, environments, scripts, and Helmfile
  moved to `4-services/`.
- Added the missing rriv-cluster `cert-manager` release because `rriv-network`
  creates a `ClusterIssuer`/cert-manager ingress annotations.
- `vault-agent-injector` and `rriv-external-vault-connect` now live in Layer 4
  because they target the rriv cluster created in Layer 3.
- Helmfile ordering was made explicit with `needs`:
  - `rriv-external-vault-connect` waits on `rriv-external-secrets` and
    `vault-agent-injector`.
  - `rriv-network` waits on `rriv-ingress-nginx`, `cert-manager`, and
    `rriv-external-secrets`.
  - `rriv-keycloak` and `rriv-chirpstack` wait on `vault-agent-injector` and
    `rriv-external-vault-connect`.
- Layer 4 must be applied **without `--wait`** because of the Layer 4/5 Vault
  dependency cycle. See `docs/layer-4-5-vault-dependency.md`.

### Layer 5: service configuration split

| Stack | State key | Owns |
|---|---|---|
| `vault-policies/` | `5-vault-policies.tfstate` | Vault ACL policies |
| `vault-identities/` | `5-vault-identities.tfstate` | userpass backend, users/entities, password outputs |
| `vault-github-actions/` | `5-vault-github-actions.tfstate` | GitHub OIDC JWT auth + firmware-signing policy/role (prod) |
| `vault-kubernetes-auth/` | `5-vault-kubernetes-auth.tfstate` | Vault Kubernetes auth backend/roles + `rriv-cluster-secrets` reads |
| `vault-kv-secrets/` | `5-vault-kv-secrets.tfstate` | Vault KV mount and application secrets |
| `keycloak-config/` | `5-keycloak-config.tfstate` | Keycloak realm and OIDC clients |
| `openfga-config/` | `5-openfga-config.tfstate` | OpenFGA permissions store |

`02-tf/modules/vault/` was split into matching submodules: `policies/`,
`identities/`, `github-actions/`, `kubernetes-auth/`, and `kv-secrets/`.
Kubernetes auth roles reference policy names as strings, so they no longer
depend on Terraform policy resources.

Other Layer 5 changes:
- Old `5-service-configuration/vault-config/` was removed.
- `keycloak-config` no longer reads Vault state. SMTP credentials come from
  `keycloak_smtp_username`/`keycloak_smtp_password` in
  `secrets-<env>.tfvars`.
- `vault-kv-secrets` reads Layer 3 DO and AWS remote states because it writes
  both DB/connection data and Keycloak admin credentials into Vault.
- `vault-kubernetes-auth` reads Layer 3 DO state and the Layer 4
  `vault-auth-token` secret.
- `vault-policies`, `vault-identities`, and `vault-github-actions` need only a
  Vault token and Spaces state backend (plus their inputs).

The Vault-related status of the old env root is now a thin legacy wrapper;
resource ownership lives in the layer stacks.

### Management environment split

`02-tf/environments/management/` is split into:

| Stack | State key | Owns |
|---|---|---|
| `dns/` | `management-dns.tfstate` | Dev/staging/prod LB IP lookups + DNS records |
| `headscale/` | `management-headscale.tfstate` | Management VPC + Headscale VPN/OIDC |

The old management root files were removed; `management/README.md` documents
the new commands and state moves. `envs/backend-management.hcl.example` was
added for the `rriv-cloud-management` bucket.

### Legacy environment roots

`02-tf/environments/{dev,staging,prod}/` are now **legacy outputs-only
wrappers**:

- No resources or providers remain there.
- They read Layer 1, Layer 3 DO/AWS, and Layer 5 remote states (Vault
  identities/kubernetes-auth, Keycloak, OpenFGA) to preserve old output names.
- Their old `backend.tfstate` objects remain in each env bucket until retired.
- They were kept to preserve existing `terraform output` workflows while the
  stacks were split; they are not part of the normal 5-layer apply path.

## Setup order for a new environment

See `docs/environment-management.md` for the shared-env layout, and each layer
README for commands. The high-level order is:

```text
00-tf-bootstrap (once)
  -> Layer 1: 1a-security-foundation -> 1b-vault-prereqs
  -> Layer 2: 2-security-services Helm -> vault-bootstrap.sh
  -> Layer 3: 3-cloud-infra/do + 3-cloud-infra/aws (either order; both need Layer 1a)
  -> Layer 4: 4-services Helm (no --wait)
  -> Layer 5: vault-policies -> vault-identities -> vault-github-actions
              -> vault-kubernetes-auth -> vault-kv-secrets
              -> keycloak-config -> openfga-config
  -> management/dns + management/headscale (after LB/Keycloak inputs exist)
  -> application deployments through CI
```

Manual handoffs still required:
- Prepare `envs/<env>.tfvars`, `secrets-<env>.tfvars`, and
  `envs/backend-<env>.hcl`.
- Save Vault recovery/root token in Proton Pass and copy/export the 1h
  `vault_token` (refresh with `2-security-services/scripts/vault-token.sh`).
- Create the Keycloak `terraform` client and put its secret in secrets.
- Set `keycloak_smtp_username`/`keycloak_smtp_password`.
- Port-forward OpenFGA for `openfga-config`.

## Environments

`dev`, `staging`, and `prod` share all Terraform/Helm code and differ only by
inputs, credentials, contexts, and state:

- `envs/<env>.tfvars` — non-secret per-env values.
- `../rriv-cloud-secrets/secrets-<env>.tfvars` — out-of-repo secrets.
- `envs/backend-<env>.hcl` — per-env Spaces bucket/keys.
- per-stack state keys in each env bucket.
- `2-security-services/environments/<env>.yaml` and
  `4-services/environments/<env>.yaml` plus chart `values-<env>.yaml`.
- `02-tf/environments/management/{dns,headscale}` is a separate management
  environment using the `rriv-cloud-management` bucket.

Full details are in `docs/environment-management.md`.

## Migration and state movement

Existing environments use `terraform state mv` (not `terraform import`) so
existing random passwords, cloud resource IDs, and Vault secret values are
preserved. Summary of movements:

| Old state | New state(s) |
|---|---|
| old `<env>/backend.tfstate` | Layer 1 (`1-security-foundation`, `1-vault-prereqs`), Layer 3 (`3-cloud-infra-do`, `3-cloud-infra-aws`), Layer 5 stacks, and legacy wrappers |
| `3-cloud-infra.tfstate` | `3-cloud-infra-do.tfstate` + `3-cloud-infra-aws.tfstate` |
| `5-vault-config.tfstate` | `5-vault-policies`, `5-vault-identities`, `5-vault-github-actions`, `5-vault-kubernetes-auth`, `5-vault-kv-secrets` |
| old `5-keycloak-config.tfstate` / `5-openfga-config.tfstate` | unchanged state keys |
| management old `backend.tfstate` | `management-dns.tfstate` + `management-headscale.tfstate` |

Exact addresses and commands are in each layer README:
`1-security-infra/README.md`, `3-cloud-infra/README.md`,
`5-service-configuration/README.md`, and `management/README.md`. For an
end-to-end existing-infrastructure procedure (including the
`scripts/migrate-existing-state.py` helper, backups, verification, and
rollback), see `docs/migration-existing-infra.md`.

## Key decisions

1. **Strict five layers, two Helm phases.** Vault Helm is Layer 2; all rriv Helm
   is Layer 4; Terraform configuration is Layer 5. Layer 4 runs before Layer 5.
2. **Layer 4/5 cycle accepted for now.** Layer 4 creates the `vault-auth` token
   Layer 5 needs; Layer 5 creates Vault roles/secrets Layer 4 workloads need.
   Layer 4 therefore runs without `--wait`. Alternative: move Vault-dependent
   Helm releases into Layer 5, documented in
   `docs/layer-4-5-vault-dependency.md`.
3. **Per-stack state, per-env bucket.** Stack code is shared; each env has its
   own Spaces bucket and each stack its own key.
4. **Least-privilege stack boundaries.** Vault policies/identities/GitHub auth
   are Vault-only; Layer 3 is split by provider; Keycloak config is independent
   of Vault state; management is split DNS vs Headscale.
5. **Vault secret custody.** Recovery/root keys are Proton Pass only; the init
   Job prints once and its logs are deleted; Terraform uses a 1-hour token.

## Validation and caveats

- `terraform fmt -check` passes for all new/changed layer directories and shared
  modules.
- Legacy dev/staging/prod env roots pass `terraform init -backend=false` and
  `terraform validate`.
- Vault init/token scripts were tested against a local `hashicorp/vault:1.16.1`
  dev server and mock CLI paths.
- No live `terraform apply`, Helm apply, or state move was executed in the
  restructuring work.
- Provider-backed `terraform init`/`validate` for the new stacks was not
  completed in some sessions because provider downloads from
  `releases.hashicorp.com` were unreliable; run `terraform init -backend=false
  && terraform validate` in each new stack before applying.

### Known follow-ups

- Decide whether to move `rriv-network`/`rriv-keycloak`/`rriv-chirpstack` into a
  post-`vault-config` Helm phase (see the Layer 4/5 decision doc).
- The GitHub Actions DO API key secret is still created by Layer 1’s
  `do-api-key` module even though the IAM role is in Layer 3’s AWS stack; moving
  that secret into the AWS stack would fully decouple it from Layer 1.
- The Vault Secrets Operator chart is installed in Layer 2 but references a
  `vault-secrets-operator` Kubernetes auth role that the Vault Terraform stacks
  do not currently define; decide whether to add the role or drop the operator.
- `keycloak-smtp-creds` in Vault still has `ignore_changes`; changing SMTP
  credentials now requires updating `keycloak_smtp_*` in secrets as well (and
  any desired Vault secret update).
- The shared `02-tf/modules/` tree is still shared by all layers; if layers need
  to be independently deployable/versioned, modules can eventually be moved
  under each layer or versioned separately.
- The legacy outputs-only wrappers and old `backend.tfstate` files can be
  retired after all environments finish the state moves.
