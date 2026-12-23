# Layer 2 — security services (Vault cluster Helm phase)

This is the Helm phase for the **Vault cluster** created by Layer 1:

- `metrics-server`
- `cert-manager`
- `vault-external-secrets`
- `rriv-vault` (the Vault Helm chart under `charts/vault/`)
- `vault-secrets-operator`

It also owns the post-Helm Vault bootstrap (`scripts/vault-bootstrap.sh`): an
idempotent Kubernetes Job that initializes Vault, prints the recovery keys/root
token once, writes the `terraform-admin` policy, and creates a 1-hour
`terraform-admin` token for Terraform.

Not in this layer:
- `vault-agent-injector` and `external-vault-connect` — these run on the
  **rriv** cluster and belong to Layer 4 (`4-services/`).
- Vault Terraform configuration (policies, auth, KV secrets, userpass) —
  Layer 5 Vault stacks (`5-service-configuration/vault-*/`).
- The Vault/cert-manager namespaces and K8s secrets — Layer 1 (`1b`).

## Prerequisites

- Layer 1 applied (`1-security-infra/1a` then `1b`). In particular the `vault`
  and `cert-manager` namespaces and the `vault-aws-access-key`,
  `vault-aws-kms-key`, `letsencrypt-ca-cert`, and `digitalocean-dns-api-key`
  secrets must exist in the Vault cluster.
- `kubectl` context `do-sfo2-vault-<env>` available (from the Vault cluster
  kubeconfig generated in Layer 1). Override with `VAULT_KUBE_CONTEXT` if
  needed.
- `helmfile`, `helm`, `kubectl`.
- Your Proton Pass vault available for the Vault recovery keys/root token.

## Commands

From `rriv-cloud/`:

```bash
cd 2-security-services
helmfile -e <dev|staging|prod> diff
helmfile -e <dev|staging|prod> apply

./scripts/vault-bootstrap.sh <dev|staging|prod>
```

If Helmfile reports that the local Vault chart dependencies are missing, build
them first:

```bash
helm dependency build charts/vault
```

### What `vault-bootstrap.sh` does

1. Creates a ConfigMap with `scripts/vault-init.sh` and
   `policies/terraform-admin.hcl`.
2. Applies the `vault-init` Job in the `vault` namespace.
3. Waits for it and prints its logs.
4. On **first init**, the Job:
   - waits for the Vault API at pod 0,
   - runs `vault operator init` (AWS KMS auto-unseal waits for Vault to become
     unsealed),
   - prints the recovery keys and initial root token,
   - writes the `terraform-admin` policy,
   - creates a 1-hour `terraform-admin` token and prints
     `export VAULT_TOKEN=...`.
5. The script prompts you to delete the Job (and therefore its pod logs) after
   you have saved the recovery keys/root token in Proton Pass. Set
   `AUTO_DELETE=1` to delete non-interactively after the logs are printed.

On a rerun where Vault is already initialized, the Job skips initialization and
does **not** try to recover the root token; it prints instructions to issue a
fresh token with `vault-token.sh`.

### Creating a fresh Terraform token later

The bootstrap token expires after 1 hour. Use the root token from Proton Pass:

```bash
2-security-services/scripts/vault-token.sh <dev|staging|prod>
```

This writes/refreshes the `terraform-admin` policy and prints a fresh 1-hour
token and `export VAULT_TOKEN=...`. The root token is only read via a prompt;
no token or root/recovery material is written to disk, AWS, or Kubernetes.

## Cleanup / custody notes

- Recovery keys and the initial root token are only printed by the init Job;
  save them in Proton Pass immediately.
- The Job's pod logs temporarily contain those values while the Job exists.
  Delete the Job (the bootstrap script offers to do this) so the values are not
  left in Kubernetes.
- The temporary Terraform token is not stored in a Kubernetes Secret.
- `vault-kubernetes.sh` at the repo root was replaced by
  `2-security-services/scripts/vault-token.sh`.
