# Layer 5 — service configuration

Terraform configuration for rriv services after the Layer 4 Helm deployments.
Each service area has its own Terraform root/state. Vault configuration is
further split so routine policy/user changes do not need Kubernetes or cloud
infrastructure state.

| Stack | State key | Owns | Minimum external inputs |
|---|---|---|---|
| `vault-policies/` | `5-vault-policies.tfstate` | Vault ACL policies only | Vault address + `terraform-admin` token + Spaces state backend |
| `vault-identities/` | `5-vault-identities.tfstate` | userpass backend, userpass users/entities/password outputs | Vault token + Spaces state backend |
| `vault-github-actions/` | `5-vault-github-actions.tfstate` | GitHub OIDC JWT auth + firmware-signing policy/role (enabled by `firmware_signing`, prod) | Vault token + Spaces state backend |
| `vault-kubernetes-auth/` | `5-vault-kubernetes-auth.tfstate` | Vault Kubernetes auth backend/roles + `rriv-cluster-secrets` reads | Vault token + Layer 3 DO state + rriv kubeconfig/cluster + Layer 4 `vault-auth-token` + Spaces state |
| `vault-kv-secrets/` | `5-vault-kv-secrets.tfstate` | Vault KV mount/secrets (Keycloak/ChirpStack/RRIV/Data API/DNS/VPN/SMTP) | Vault token + Layer 3 DO/AWS states + Spaces state |
| `keycloak-config/` | `5-keycloak-config.tfstate` | Keycloak realm and OIDC clients | Keycloak URL + `keycloak_client_secret` + SMTP vars + Spaces state |
| `openfga-config/` | `5-openfga-config.tfstate` | OpenFGA permissions store | OpenFGA localhost port-forward + Spaces state |

Not in this layer:
- App deployments (`rriv-api`, `auth-api`, `data-api`, `web`) remain in their
  CI/GitHub Actions pipelines; run them after Layer 5.
- `rriv-auth-model`/`auth-api-creds` workflows remain external to Terraform.
- `02-tf/environments/management/` is now split into `dns/` and `headscale/`;
  apply after Layer 4/5 and the prod Keycloak configuration.

The Layer 4/5 dependency cycle and the alternative of moving some Layer 4 Helm
releases into this layer are documented in
[`docs/layer-4-5-vault-dependency.md`](../docs/layer-4-5-vault-dependency.md).

## Prerequisites

- Layers 1–4 applied.
- Vault 1h `terraform-admin` token in `secrets-<env>.tfvars` as
  `vault_token`, or export a fresh one:
  `2-security-services/scripts/vault-token.sh <env>`.
- Out-of-repo `secrets-<env>.tfvars` includes:
  - `vault_token`
  - `do_token_rriv_cert_manager`
  - `spaces_access_key_id`, `spaces_secret_access_key`
  - `keycloak_client_secret` (manual `terraform` client)
  - `keycloak_smtp_username`, `keycloak_smtp_password` (copy current values
    from the existing Vault `secret/keycloak-smtp-creds` secret, or set desired)
- `envs/<env>.tfvars` includes `env`, `do_region`, `state_bucket`,
  `firmware_signing` (`true` only in prod).
- `envs/backend-<env>.hcl` exists (gitignored).

## Vault stacks

All Vault stacks are under `5-service-configuration/<stack>/` and use the
Vault provider. A policy-only update is just the `vault-policies` stack:

```bash
cd 5-service-configuration/vault-policies
terraform init \
  -backend-config=../../envs/backend-<env>.hcl \
  -backend-config=key=5-vault-policies.tfstate
terraform apply \
  -var-file=../../envs/<env>.tfvars \
  -var-file=../../../rriv-cloud-secrets/secrets-<env>.tfvars
```

| Stack | Command/state key | Notes |
|---|---|---|
| `vault-policies` | `5-vault-policies.tfstate` | Vault-only; no remote state reads. Run first. |
| `vault-identities` | `5-vault-identities.tfstate` | Vault-only; userpass + random password outputs. |
| `vault-github-actions` | `5-vault-github-actions.tfstate` | Vault-only; dev/staging has `firmware_signing=false` so no resources; prod creates them. |
| `vault-kubernetes-auth` | `5-vault-kubernetes-auth.tfstate` | Reads `cloud-infra-do` state and rriv kubeconfig; reads `vault-auth-token`. |
| `vault-kv-secrets` | `5-vault-kv-secrets.tfstate` | Reads `cloud-infra-do` + `cloud-infra-aws` state. |

Run in this order for a fresh environment:
`vault-policies` → `vault-identities` → `vault-github-actions` →
`vault-kubernetes-auth` → `vault-kv-secrets`.

`vault-kubernetes-auth` and `vault-kv-secrets` are independent of each other
after policies exist, but both should finish before Layer 4 Keycloak/ChirpStack
can become healthy.

The `vault-kv-secrets` module keeps the existing `keycloak_smtp_creds` Vault
secret (`ignore_changes` on its data), but `keycloak-config` no longer reads it
from Vault state; it receives `keycloak_smtp_username`/`keycloak_smtp_password`
from `secrets-<env>.tfvars`.

## Keycloak configuration

Before applying, create the `terraform` service-account client in Keycloak
(once per environment) using the admin credentials from Layer 3
(`keycloak_admin_username`/`keycloak_admin_password`) or Vault
`secret/keycloak-db-creds`:

- Client ID: `terraform`
- Client authentication enabled
- Service accounts roles enabled, realm role `admin` assigned
- Valid redirect/root URLs: `https://auth.<env>.rriv.org` (or `https://auth.rriv.org` for prod)

Put its client secret in `secrets-<env>.tfvars` as `keycloak_client_secret`.
Wait for Keycloak to be running and certs/ingress ready, then:

```bash
cd 5-service-configuration/keycloak-config
terraform init \
  -backend-config=../../envs/backend-<env>.hcl \
  -backend-config=key=5-keycloak-config.tfstate
terraform apply \
  -var-file=../../envs/<env>.tfvars \
  -var-file=../../../rriv-cloud-secrets/secrets-<env>.tfvars
```

This stack no longer reads Layer 5 Vault state. Keycloak updates need only
Keycloak credentials (and SMTP inputs) + Spaces state backend.

## OpenFGA configuration

Port-forward OpenFGA in the rriv cluster first:

```bash
kubectl --context do-sfo2-rriv-<env> -n default \
  port-forward svc/rriv-openfga 8080:8080 8081:8081 &
```

Then:

```bash
cd 5-service-configuration/openfga-config
terraform init \
  -backend-config=../../envs/backend-<env>.hcl \
  -backend-config=key=5-openfga-config.tfstate
terraform apply
```

## Migrating from the old Layer 5 states

If Layer 5 was already applied before the Vault/config split, move the old
state out of `5-vault-config.tfstate` (and keep `5-keycloak-config.tfstate` /
`5-openfga-config.tfstate` as-is):

| New state | Old address |
|---|---|
| `5-vault-policies.tfstate` | `module.vault_config.vault_policy.*` (all policies except firmware-signing) |
| `5-vault-identities.tfstate` | `module.vault_config.vault_auth_backend.userpass`, `module.vault_config.vault_identity_entity.*`, `module.vault_config.vault_generic_endpoint.*`, `module.vault_config.vault_identity_entity_alias.*`, `module.vault_config.random_password.*` |
| `5-vault-github-actions.tfstate` | `module.vault_config.vault_jwt_auth_backend.github_actions[0]`, `module.vault_config.vault_policy.firmware_signing_policy[0]`, `module.vault_config.vault_jwt_auth_backend_role.firmware_release[0]` (prod) |
| `5-vault-kubernetes-auth.tfstate` | `module.vault_config.vault_auth_backend.kubernetes_rriv`, `module.vault_config.vault_kubernetes_auth_backend_config.rriv_config`, `module.vault_config.vault_kubernetes_auth_backend_role.*`, `module.rriv_cluster_secrets` |
| `5-vault-kv-secrets.tfstate` | `module.vault_config.vault_mount.app_secrets`, `module.vault_config.vault_kv_secret_v2.*` |

Because the old Vault configuration was one module, moving resources into
smaller stacks requires per-resource `terraform state mv` commands (or moving
module shards); use locally pulled states with
`terraform state mv -state=<old>.tfstate -state-out=<new>.tfstate` and push both
states back. The old `5-vault-config.tfstate` can remain as legacy/empty.

If migrating from before the Layer 3 split, see `3-cloud-infra/README.md` for
moving `3-cloud-infra.tfstate` to `3-cloud-infra-do.tfstate` /
`3-cloud-infra-aws.tfstate`; the old legacy env wrappers were updated to read
the split states.

## Notes

- The Layer 2 `terraform-admin` token expires after 1 hour. Refresh it with
  `2-security-services/scripts/vault-token.sh <env>` and update `vault_token`
  if expired.
- Vault Kubernetes auth roles now reference policy names as strings rather than
  Terraform policy resources, so `vault-kubernetes-auth` no longer depends on
  the policies stack state.
- Vault userpass/users and GitHub firmware auth are Vault-only stacks; they do
  not need Kubernetes or cloud provider credentials.
- `vault-kv-secrets` still needs both Layer 3 DO and AWS remote states because
  it writes Keycloak admin credentials (AWS) and DB/Keycloak connection data
  (DO) into Vault.
- `keycloak-config` no longer reads `vault-config` state; SMTP inputs come from
  secrets.
