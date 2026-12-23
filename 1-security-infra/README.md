# Layer 1 — security infrastructure

Terraform for the cloud infrastructure Vault depends on: the shared VPC, the
Vault AWS IAM user/KMS key and DO API keys, the `vault-<env>` DOKS cluster,
and the namespaces/Kubernetes secrets that the Vault Helm release needs.

Strict 5-layer model: this is Layer 1. Layer 2 (Vault Helm + Vault init) is in
`2-security-services/`, Layer 3 (cloud infra) is in `3-cloud-infra/`, Layer 4
(rriv Helm) is in `4-services/`, and Layer 5 (service configuration) is in
`5-service-configuration/`.

## Sub-stacks

| Stack | State key | Owns |
|---|---|---|
| `1a-security-foundation` | `1-security-foundation.tfstate` | VPC, Vault IAM user/KMS, DO API keys, `vault-<env>` DOKS cluster |
| `1b-vault-prereqs` | `1-vault-prereqs.tfstate` | `vault` + `cert-manager` namespaces, Vault K8s secrets (`vault-aws-access-key`, `vault-aws-kms-key`, `letsencrypt-ca-cert`, `digitalocean-dns-api-key`) |

`1b` reads the cluster host/token/CA from `1a` via `terraform_remote_state`.

## Prerequisites

- The Spaces state bucket and access key exist; the bucket name for the env is
  in `envs/<env>.tfvars` as `state_bucket`.
- `spaces_access_key_id` and `spaces_secret_access_key` are in the out-of-repo
  `../rriv-cloud-secrets/secrets-<env>.tfvars` (the old env roots also need
  these now for reading the security state).
- `envs/backend-<env>.hcl` exists for the env and contains bucket, endpoint and
  Spaces keys (same content as the old env backend, without a `key`). You can
  copy `02-tf/environments/_example/backend.hcl.example`; `envs/backend-*.hcl`
  is gitignored.
- `terraform` >= 1.12.1.

## Commands

From `rriv-cloud/`:

```bash
cd 1-security-infra/1a-security-foundation
terraform init \
  -backend-config=../../envs/backend-<env>.hcl \
  -backend-config=key=1-security-foundation.tfstate
terraform apply \
  -var-file=../../envs/<env>.tfvars \
  -var-file=../../../rriv-cloud-secrets/secrets-<env>.tfvars

cd ../1b-vault-prereqs
terraform init \
  -backend-config=../../envs/backend-<env>.hcl \
  -backend-config=key=1-vault-prereqs.tfstate
terraform apply \
  -var-file=../../envs/<env>.tfvars \
  -var-file=../../../rriv-cloud-secrets/secrets-<env>.tfvars
```

## Migrating an existing environment

Back up the old state first, then move the modules out of the old env root into
the new stacks. Run `1a` first, then `1b`, then update the old env root.

```bash
cd 02-tf/environments/<env>
terraform state pull > backup-<env>-<date>.tfstate
```

`1a` state moves (old root → `1-security-foundation.tfstate`):

| Old address | New address |
|---|---|
| `module.<env>_do_sfo2_vpc` | `module.vpc` |
| `module.<env>_aws_us-west-1_vault` | `module.vault_iam` |
| `module.<env>_aws_us-west-1_do_api_key` | `module.do_api_key` |
| `module.<env>_do_sfo2_k8s_vault_cluster` | `module.vault_cluster` |

`1b` state move (old root → `1-vault-prereqs.tfstate`):

| Old address | New address |
|---|---|
| `module.<env>_k8s_sfo2_vault_cluster_secrets` | `module.vault_cluster_secrets` |

The two namespaces are new resources in `1b`; they already exist in existing
clusters, so import them into `1b` state before applying:

```bash
terraform import kubernetes_namespace_v1.vault vault
terraform import kubernetes_namespace_v1.cert_manager cert-manager
```

For a fresh environment, do not import; the apply creates the namespaces.

Remove the old `module.<env>_helm_setup` from the old state (the operators are
installed by the Helm phases instead; the null resources have no external
effect):

```bash
terraform state rm 'module.<env>_helm_setup'
```

Then apply the old env root; it now reads `1a`/`1b` outputs through
`module.security_infra` (source `02-tf/modules/remote-state/security-infra`).
Check both new stacks and the old root show no resource changes (the Vault
kubeconfig `local_file` and cluster resources now live in `1a` state).
Use `terraform state mv -state=<old>.tfstate -state-out=<new>.tfstate` with
locally pulled copies of both states, then push both states back.

## Notes

- `helm_setup` is removed from the old env roots; cert-manager,
  external-secrets and VSO are installed by the Helm phases (Layer 2 Vault
  cluster, Layer 4 rriv cluster), not by this layer.
- `1b` creates namespaces before the Helm releases; if a Helm release uses
  `createNamespace: true` and the namespace already exists, adjust the Helm
  release to use the existing namespace.
- The old env roots are now legacy outputs-only wrappers reading the layer
  remote states; their old `backend.tfstate` remains until retired.
- `envs/staging.tfvars` assumes the staging Spaces bucket is
  `rriv-cloud-staging` (the old staging backend was blank); update both if the
  real bucket name differs.
- `1a` normalizes all envs to the DigitalOcean provider `2.53.0`; prod's old
  root pinned `2.47.0`, so watch the prod plan after the state move.
