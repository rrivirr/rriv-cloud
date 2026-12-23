# Layer 5 — service configuration

Terraform configuration for the rriv services that are configured after the
Layer 4 Helm deployments. This layer is split into three independent Terraform
stacks because each service has a different provider/bootstrap gate.

| Stack | State key | Owns | Depends on |
|---|---|---|---|
| `vault-config/` | `5-vault-config.tfstate` | Vault policies, auth backends/roles, KV secrets, userpass/identities, GitHub Actions firmware signing (prod), and `rriv_cluster_secrets` | Layer 2 Vault token, Layer 3 cloud outputs, Layer 4 `vault-auth-token` |
| `keycloak-config/` | `5-keycloak-config.tfstate` | Keycloak realm and OIDC clients (rrivctl, auth-api, rriv-api, data-api, web, headscale in dev) | Layer 4 Keycloak running + manual `terraform` client, `vault-config` outputs |
| `openfga-config/` | `5-openfga-config.tfstate` | OpenFGA permissions store | Layer 4 OpenFGA running + localhost port-forward |

Not in this layer:
- App deployments (`rriv-api`, `auth-api`, `data-api`, `web`) remain in their
  CI/GitHub Actions pipelines; run them after Layer 5.
- `rriv-auth-model`/`auth-api-creds` workflows remain external to Terraform.
- `02-tf/environments/management/` (DNS records + Headscale VPN) remains a
  separate management stack, applied after Layer 4/5 and the prod Keycloak
  configuration.

> The Layer 4/5 dependency cycle and the alternative of moving some Layer 4
> Helm releases into this layer are documented in
> [`docs/layer-4-5-vault-dependency.md`](../docs/layer-4-5-vault-dependency.md).

## Prerequisites

- Layers 1–4 applied.
- Vault layer 2 bootstrap token (1h) in `secrets-<env>.tfvars` as
  `vault_token`, or export a fresh one:
  `2-security-services/scripts/vault-token.sh <env>`.
- Out-of-repo `secrets-<env>.tfvars` includes:
  - `vault_token`
  - `do_token_rriv_cert_manager`
  - `spaces_access_key_id`, `spaces_secret_access_key`
  - `keycloak_client_secret` (manual `terraform` client; see below)
- `envs/<env>.tfvars` includes `env`, `do_region`, `state_bucket`, and
  `firmware_signing` (`true` in prod).
- `envs/backend-<env>.hcl` exists (gitignored).

## Order and commands

Run from `rriv-cloud/`.

### 1. Vault configuration

```bash
cd 5-service-configuration/vault-config
terraform init \
  -backend-config=../../envs/backend-<env>.hcl \
  -backend-config=key=5-vault-config.tfstate
terraform apply \
  -var-file=../../envs/<env>.tfvars \
  -var-file=../../../rriv-cloud-secrets/secrets-<env>.tfvars
```

This creates the Vault KV secrets and Kubernetes auth roles, including
`keycloak-db-creds`, `chirpstack-db-creds`, `digitalocean-dns-api-key`, and the
service roles. After this runs, Layer 4 Keycloak/ChirpStack pods and
cert-manager/ExternalSecrets can become ready.

### 2. Keycloak configuration

Before applying, create the `terraform` service-account client in Keycloak
(once per environment) using the admin credentials stored in Vault under
`secret/keycloak-db-creds` (or Layer 3 outputs `keycloak_admin_username/password`):

- Client ID: `terraform`
- Client authentication enabled
- Service accounts roles enabled, realm role `admin` assigned
- Valid redirect/root URLs: `https://auth.<env>.rriv.org` (or `https://auth.rriv.org` for prod)

Put its client secret into `secrets-<env>.tfvars` as `keycloak_client_secret`.
Wait for Keycloak to be running and the cert/ingress to be ready, then:

```bash
cd 5-service-configuration/keycloak-config
terraform init \
  -backend-config=../../envs/backend-<env>.hcl \
  -backend-config=key=5-keycloak-config.tfstate
terraform apply \
  -var-file=../../envs/<env>.tfvars \
  -var-file=../../../rriv-cloud-secrets/secrets-<env>.tfvars
```

### 3. OpenFGA configuration

OpenFGA's provider connects to `http://localhost:8080`, so port-forward the
OpenFGA service in the rriv cluster first:

```bash
kubectl --context do-sfo2-rriv-<env> -n default \
  port-forward svc/rriv-openfga 8080:8080 8081:8081 &
```

Then, in another terminal:

```bash
cd 5-service-configuration/openfga-config
terraform init \
  -backend-config=../../envs/backend-<env>.hcl \
  -backend-config=key=5-openfga-config.tfstate
terraform apply
```

## Migrating from the old `02-tf/environments/<env>` root

Back up the old state, then move the remaining modules out of the old env root
into the Layer 5 states:

| New state | Old address | New address |
|---|---|---|
| `5-vault-config.tfstate` | `module.<env>_k8s_sfo2_rriv_cluster_secrets` | `module.rriv_cluster_secrets` |
| `5-vault-config.tfstate` | `module.<env>_vault_sfo2` | `module.vault_config` |
| `5-keycloak-config.tfstate` | `module.<env>_keycloak_sfo2` | `module.keycloak_config` |
| `5-openfga-config.tfstate` | `module.<env>_openfga` (dev/prod) | `module.openfga_config` |

Use `terraform state mv -state=<old>.tfstate -state-out=<new>.tfstate` with
locally pulled states, then push all states back.

The old `02-tf/environments/<env>` roots are now legacy outputs-only wrappers
(reading Layer 1/3/5 remote states); they manage no resources. Their
`backend.tfstate` and backend config are retained for audit/compatibility until
retired. `02-tf/environments/management` remains the separate management
environment for DNS and Headscale.

## Notes

- The Layer 2 `terraform-admin` token expires after 1 hour. Refresh it with
  `2-security-services/scripts/vault-token.sh <env>` and update
  `vault_token` if the token has expired.
- The Vault Kubernetes `terraform` role was removed; Terraform uses the
  short-lived token from Layer 2 instead.
- `vault-config` enables the GitHub Actions OIDC firmware-signing policy in
  prod (`firmware_signing = true`).
- After Layer 5, apply `02-tf/environments/management/` for DNS/Headscale and
  deploy the application services through their CI pipelines.
