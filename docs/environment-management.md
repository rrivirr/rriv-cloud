# How environments are managed

The five layers are **shared stack code**. `dev`, `staging`, and `prod` are not
copies of Terraform/Helm directories; they are different inputs, state files,
and credentials applied to the same layer code.

## Shared code, per-env inputs/state

| Concern | Where it lives |
|---|---|
| Shared Terraform code | `1-security-infra/`, `3-cloud-infra/`, `5-service-configuration/`, and `02-tf/modules/` |
| Per-env non-secret values | `envs/dev.tfvars`, `envs/staging.tfvars`, `envs/prod.tfvars` |
| Per-env backend config | `envs/backend-<env>.hcl` (gitignored; bucket + Spaces keys) |
| Per-env Terraform secrets | out-of-repo `../rriv-cloud-secrets/secrets-<env>.tfvars` |
| Per-env state bucket | `rriv-cloud-dev`, `rriv-cloud-staging`, `rriv-cloud-prod` |
| Per-stack state key | one key per stack in that env’s bucket (e.g. `3-cloud-infra-do.tfstate`) |
| Per-env Helm contexts | `2-security-services/environments/<env>.yaml`, `4-services/environments/<env>.yaml` |
| Per-env Helm values | `charts/.../values-<env>.yaml` in Layers 2 and 4 |
| Management env | `02-tf/environments/management/{dns,headscale}/` using the `rriv-cloud-management` bucket |

Every Terraform stack is invoked with the same pattern:

```bash
terraform init \
  -backend-config=<path>/envs/backend-<env>.hcl \
  -backend-config=key=<stack-state-key>.tfstate
terraform apply \
  -var-file=<path>/envs/<env>.tfvars \
  -var-file=<path>/../rriv-cloud-secrets/secrets-<env>.tfvars
```

Stacks that need no per-env Terraform variables (for example
`5-service-configuration/openfga-config`) still use the per-env backend
config/state key and simply omit var files.

## Layers and envs

- **Layer 1** (`1-security-infra`): two stacks per env — `1a-security-foundation`
  and `1b-vault-prereqs`. Separate state keys: `1-security-foundation.tfstate`,
  `1-vault-prereqs.tfstate`.
- **Layer 2** (`2-security-services`): Helmfile `-e <env>` using
  `environments/<env>.yaml` plus the Vault chart values for that env; bootstrap
  script takes `<env>`.
- **Layer 3** (`3-cloud-infra`): shared DO and AWS stacks per env; states
  `3-cloud-infra-do.tfstate` and `3-cloud-infra-aws.tfstate`.
- **Layer 4** (`4-services`): Helmfile `-e <env>` using
  `environments/<env>.yaml` and per-env chart values; contexts are
  `do-sfo2-rriv-<env>`.
- **Layer 5** (`5-service-configuration`): shared stacks per env with state
  keys `5-vault-policies.tfstate`, `5-vault-identities.tfstate`,
  `5-vault-github-actions.tfstate`, `5-vault-kubernetes-auth.tfstate`,
  `5-vault-kv-secrets.tfstate`, `5-keycloak-config.tfstate`,
  `5-openfga-config.tfstate`.
- **Management** (`02-tf/environments/management`): `dns/` and `headscale/`
  stacks use the `rriv-cloud-management` bucket with state keys
  `management-dns.tfstate`, `management-headscale.tfstate`.

`02-tf/environments/{dev,staging,prod}` are legacy outputs-only wrappers. They
read the layer remote states and manage no resources. Their old
`backend.tfstate` objects are retained in each env bucket until retired.

## Adding a new environment

1. Create the Spaces bucket and `envs/backend-<new-env>.hcl`; add
   `envs/<new-env>.tfvars` and `secrets-<new-env>.tfvars`.
2. Add `environments/<new-env>.yaml` to Layers 2 and 4 and any needed
   `values-<new-env>.yaml` chart files.
3. Add provider/account token entries where the code requires them (currently
   management DNS LB-IP providers and Vault/Keycloak URLs are the main
   env-specific pieces).
4. Apply in order: Layer 1a → 1b → Layer 2 → Vault bootstrap → Layer 3 DO/AWS →
   Layer 4 → Layer 5 Vault stacks → Keycloak config → OpenFGA config.
5. Existing environments instead require the `terraform state mv` steps in the
   layer READMEs to move resources from the old monolithic states into the
   per-stack state keys.

No per-env stack code should be duplicated. If an env needs different behavior,
prefer a variable in `envs/<env>.tfvars` (for example `enable_github_actions`,
`firmware_signing`, cluster sizes/versions) over a branch copy.
