# Layer 3 — cloud infrastructure

Terraform for the cloud resources the rest of rriv cloud needs, excluding
Vault's own infrastructure (Layer 1):

- DigitalOcean Postgres cluster (`postgresdb`): databases/users/pool/CA cert and connection strings.
- `rriv-<env>` DigitalOcean Kubernetes cluster (the app/Helm cluster).
- Keycloak bootstrap admin credentials in AWS Secrets Manager (delivered through
  the Vault module in Layer 5).
- GitHub Actions OIDC role/policy in AWS (`enable_github_actions = true` in
  dev/staging, `false` in prod to preserve the existing setup).

It consumes the shared VPC and the GitHub Actions DO API key secret ARN from
Layer 1 (`1a-security-foundation`). Layer 3 itself does not require Layer 2 to
have run, but the overall layer order is Layer 1 → Layer 2 → Layer 3.

Not in this layer:
- `rriv-cluster-secrets` — reads the `vault-auth` token created by Layer 4
  Helm, so it lives in Layer 5 (`5-service-configuration/vault-config/`).
- Vault/Keycloak/OpenFGA Terraform configuration — Layer 5.

## State and prerequisites

- State key: `3-cloud-infra.tfstate` in the per-env Spaces bucket.
- Layer 1 applied (`1-security-infra/1a` and `1b`); Layer 3 reads the
  Layer 1 state via `02-tf/modules/remote-state/security-infra`.
- `envs/<env>.tfvars` contains the shared env values, including the rriv
  cluster sizing/version and `enable_github_actions`.
- Out-of-repo `secrets-<env>.tfvars` contains `do_token`,
  `spaces_access_key_id`, and `spaces_secret_access_key`.
- `envs/backend-<env>.hcl` exists (copy from
  `02-tf/environments/_example/backend.hcl.example`; gitignored).

## Commands

From `rriv-cloud/`:

```bash
cd 3-cloud-infra
terraform init \
  -backend-config=../envs/backend-<env>.hcl \
  -backend-config=key=3-cloud-infra.tfstate
terraform apply \
  -var-file=../envs/<env>.tfvars \
  -var-file=../../rriv-cloud-secrets/secrets-<env>.tfvars
```

## Migrating an existing environment

Back up the old env state first, then move the modules out of the old env root
into the Layer 3 state. Run this after Layer 1 has been moved.

`3-cloud-infra.tfstate` state moves (old root → Layer 3):

| Old address | New address |
|---|---|
| `module.<env>_aws_us-west-1_keycloak_bootstrap_creds` | `module.keycloak_bootstrap_creds` |
| `module.<env>_do_sfo2_postgresdb` | `module.postgresdb` |
| `module.<env>_aws_us-west-1_github_actions` (dev/staging only) | `module.github_actions[0]` |
| `module.<env>_do_sfo2_k8s_rriv_cluster` | `module.rriv_cluster` |

Use `terraform state mv -state=<old>.tfstate -state-out=<new>.tfstate` with
locally pulled copies of both states, then push both states back. Prod has no
GitHub Actions module in state (`enable_github_actions = false`).

The old env root reads Layer 3 outputs through `module.cloud_infra`
(source `02-tf/modules/remote-state/cloud-infra`) and is now a legacy
outputs-only wrapper. After the move, apply Layer 3 and then the old env root;
check both show no unexpected changes. Layer 4 Helm is in `4-services/`; the
remaining Vault/Keycloak/OpenFGA modules and `rriv-cluster-secrets` are in
`5-service-configuration/`.

## Output contract

Layer 3 exposes:
- `rriv_cluster_kubeconfig_path` / `rriv_cluster_hostname` / `rriv_cluster_id`
  / `rriv_cluster_token` / `rriv_cluster_ca_certificate` — used by Layer 4
  Helm and Layer 5 Kubernetes/Vault configuration.
- Postgres: `rriv_app_pool_connection_string`,
  `rriv_app_direct_connection_string`, `keycloak_db_*`, `postgresql_ca_cert`,
  `rriv_api_database_url`, `data_api_database_url`.
- Keycloak bootstrap: `keycloak_admin_username`, `keycloak_admin_password`.
- `github_actions_role_arn` (null in prod).

## Notes

- `do_token` from the secrets file is used by the DigitalOcean provider;
  `do_github_actions_api_key`/`do_token_rriv_cert_manager` are still needed by
  Layer 1, not Layer 3.
- The new Layer 3 root uses DigitalOcean provider `2.53.0` for all envs; prod's
  old root pinned `2.47.0`, so watch the prod plan after the state move.
- `rriv_cluster` uses `k8s_version` from `envs/<env>.tfvars` to preserve the
  current cluster versions (dev `1.34.12-do.2`, staging `1.33.1-do.5`, prod
  `1.34.1-do.0`).
