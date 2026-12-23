# Layer 3 — cloud infrastructure

Layer 3 is split by cloud/provider so DigitalOcean and AWS changes do not share
a Terraform root or provider credentials:

| Stack | State key | Owns | Providers |
|---|---|---|---|
| `do/` | `3-cloud-infra-do.tfstate` | DigitalOcean Postgres (`postgresdb`) and the `rriv-<env>` DOKS cluster | `digitalocean` |
| `aws/` | `3-cloud-infra-aws.tfstate` | Keycloak bootstrap admin creds in AWS Secrets Manager and GitHub Actions OIDC role/policy | `aws` |

Both stacks read the shared VPC from Layer 1a via
`02-tf/modules/remote-state/security-foundation`. The AWS stack also reads the
GitHub Actions DO API key secret ARN from Layer 1a. Neither stack needs Layer
1b or Layer 2 state to plan.

Not in this layer:
- `rriv-cluster-secrets` — reads the `vault-auth` token created by Layer 4
  Helm, so it lives in Layer 5 (`5-service-configuration/vault-kubernetes-auth/`).
- Vault/Keycloak/OpenFGA Terraform configuration — Layer 5.

## Prerequisites

- Layer 1 applied (`1-security-infra/1a`; `1b` is also part of Layer 1, but this
  split only reads `1a-security-foundation.tfstate`).
- `envs/<env>.tfvars` contains the shared env values, including rriv cluster
  sizing/version and `enable_github_actions` (`true` dev/staging, `false` prod).
- Out-of-repo `secrets-<env>.tfvars` contains `do_token` (for the DO stack),
  `do_github_actions_api_key` (used by Layer 1 to write the AWS secret),
  `spaces_access_key_id`, and `spaces_secret_access_key`.
- `envs/backend-<env>.hcl` exists (gitignored).

## Commands

From `rriv-cloud/`:

### DigitalOcean stack

```bash
cd 3-cloud-infra/do
terraform init \
  -backend-config=../../envs/backend-<env>.hcl \
  -backend-config=key=3-cloud-infra-do.tfstate
terraform apply \
  -var-file=../../envs/<env>.tfvars \
  -var-file=../../../rriv-cloud-secrets/secrets-<env>.tfvars
```

### AWS stack

```bash
cd 3-cloud-infra/aws
terraform init \
  -backend-config=../../envs/backend-<env>.hcl \
  -backend-config=key=3-cloud-infra-aws.tfstate
terraform apply \
  -var-file=../../envs/<env>.tfvars \
  -var-file=../../../rriv-cloud-secrets/secrets-<env>.tfvars
```

The AWS stack needs AWS credentials; the DO stack needs DigitalOcean
credentials. Both need Spaces state access.

## Migrating from the earlier monolithic Layer 3 state

If Layer 3 was previously applied as one root (`3-cloud-infra.tfstate`), move
the modules out of that state into the two new states:

| New state | Old address | New address |
|---|---|---|
| `3-cloud-infra-do.tfstate` | `module.postgresdb` | `module.postgresdb` |
| `3-cloud-infra-do.tfstate` | `module.rriv_cluster` | `module.rriv_cluster` |
| `3-cloud-infra-aws.tfstate` | `module.keycloak_bootstrap_creds` | `module.keycloak_bootstrap_creds` |
| `3-cloud-infra-aws.tfstate` | `module.github_actions` | `module.github_actions` (index `[0]` where enabled) |

Use `terraform state mv -state=<old>.tfstate -state-out=<new>.tfstate` with
locally pulled states, then push both states back. Old `3-cloud-infra.tfstate`
can remain as legacy/empty.

The old `02-tf/environments/<env>` roots are legacy outputs-only wrappers
reading the DO/AWS Layer 3 states separately.

## Output contract

`do/` outputs:
- DB: `rriv_app_pool_connection_string`,
  `rriv_app_direct_connection_string`, `keycloak_db_*`, `postgresql_ca_cert`,
  `rriv_api_database_url`, `data_api_database_url`.
- rriv cluster: `rriv_cluster_kubeconfig`,
  `rriv_cluster_kubeconfig_path`, `rriv_cluster_hostname`, `rriv_cluster_id`,
  `rriv_cluster_token`, `rriv_cluster_ca_certificate`.

`aws/` outputs:
- `keycloak_admin_username`, `keycloak_admin_password`
- `github_actions_role_arn` (null in prod)

## Notes

- The old Layer 1 `do-api-key` module still creates both the Vault DNS secret
  and the GitHub Actions DO API key secret. Moving the GitHub Actions secret to
  the AWS stack is a possible follow-up cleanup.
- The new Layer 3 roots use DigitalOcean provider `2.53.0`; prod's earlier root
  pinned `2.47.0`, so watch the prod plan after state moves.
- `rriv_cluster` uses `k8s_version` from `envs/<env>.tfvars` to preserve the
  current cluster versions (dev `1.34.12-do.2`, staging `1.33.1-do.5`, prod
  `1.34.1-do.0`).
