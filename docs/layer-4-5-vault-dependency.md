# Layer 4 / Layer 5 dependency cycle and `--wait` decision

**Status:** Current decision — provisional; revisit if we want wait-safe Helm or a
fully sequential setup flow.

## Current decision

We are using the strict five-layer model with two Helm phases:

- **Layer 2** (`2-security-services/`) — Vault cluster Helm phase.
- **Layer 4** (`4-services/`) — rriv cluster Helm phase, containing **all**
  rriv Helm releases.
- **Layer 5** (`5-service-configuration/`) — Terraform service configuration:
  Vault stacks (`vault-policies` → `vault-identities` → `vault-github-actions` →
  `vault-kubernetes-auth` → `vault-kv-secrets`) → `keycloak-config` →
  `openfga-config`.

Layer 4 runs before Layer 5 and must be applied **without `--wait`** (or
`wait: true` in Helmfile). Some Layer 4 resources are expected to remain
pending until Layer 5’s Vault stacks (`vault-kubernetes-auth` + `vault-kv-secrets`) have run.

Layer 4 artifacts total 10 releases: `cert-manager`, `metrics-server`,
`rriv-external-secrets`, `vault-agent-injector`,
`rriv-external-vault-connect`, `rriv-ingress-nginx`, `rriv-network`,
`rriv-keycloak`, `rriv-chirpstack`, `rriv-openfga`.

The first six are generally ready without Layer 5. The Vault-dependent releases
are `rriv-network`, `rriv-keycloak`, and `rriv-chirpstack`.

## Why the dependency exists

There is a two-way dependency between Layers 4 and 5:

| Direction | Dependency |
|---|---|
| **Layer 4 → Layer 5** | `rriv-external-vault-connect` creates the `vault-system/vault-auth` ServiceAccount, token, and CA in the rriv cluster. Layer 5’s `vault-kubernetes-auth` reads `vault-auth-token` via `rriv-cluster-secrets` to configure Vault’s Kubernetes auth backend. Layer 5 cannot run before Layer 4 creates that token. |
| **Layer 5 → Layer 4** | Keycloak and ChirpStack pods use Vault Agent injection. They wait for Layer 5 to create the Vault roles (`keycloak`, `chirpstack`) and secrets (`keycloak-db-creds`, `chirpstack-db-creds`). |
| **Layer 5 → Layer 4** | `rriv-network` creates the `ClusterSecretStore` and ExternalSecrets (notably `digitalocean-dns-api-key` in the `cert-manager` namespace) that depend on Vault role `services-external-secrets` and Vault secret `digitalocean-dns-api-key`. cert-manager ingress TLS waits for that DNS key. |

So Layer 5 needs the Layer 4 token, while the Vault-dependent Layer 4 resources
need Layer 5 Vault configuration.

## Current run order

1. `4-services`: `helmfile -e <env> apply` without `--wait`.
   - Manifests for `rriv-network`, `rriv-keycloak`, and `rriv-chirpstack` are
     created, but Vault Agent init containers / ExternalSecrets / cert-manager
     issuance do not become healthy yet.
2. Apply the Layer 5 Vault stacks: `vault-policies` → `vault-identities` →
   `vault-github-actions` → `vault-kubernetes-auth` → `vault-kv-secrets`.
   - Creates Vault policies, identities, Kubernetes auth roles, and KV secrets.
3. Layer 5 Vault-dependent Layer 4 resources now reconcile:
   - Vault Agent injects Keycloak/ChirpStack credentials.
   - External Secrets syncs the DNS key into `cert-manager`.
   - cert-manager issues the ingress certificate.
4. Keycloak becomes usable; create/confirm the manual `terraform` Keycloak
   client, then apply `5-service-configuration/keycloak-config`.
5. Port-forward OpenFGA and apply `5-service-configuration/openfga-config`.

After Layer 5, verify with `kubectl --context do-sfo2-rriv-<env> -n default get
pods` (and certs/secrets). If ingress/ExternalSecret needs a nudge, re-run:

```bash
cd 4-services
helmfile -e <env> sync --selector name=rriv-network
```

## Alternative considered: move `4b` into Layer 5

It is technically possible to move the Vault-dependent Layer 4 releases into
Layer 5, preserving sequential `1 → 2 → 3 → 4 → 5` execution:

```text
Layer 4 (waitable):
  cert-manager, metrics-server, rriv-external-secrets,
  vault-agent-injector, rriv-external-vault-connect, rriv-ingress-nginx

Layer 5:
  1. Vault stacks (Terraform) — `vault-kubernetes-auth` reads Layer 4 token;
     `vault-kv-secrets` writes secrets
  2. rriv-network, rriv-keycloak, rriv-chirpstack (Helm, can use --wait)
  3. keycloak-config (Terraform)
  4. openfga-config (Terraform, after OpenFGA port-forward)
```

This still breaks the same dependency cycle, just inside Layer 5 instead of by
accepting pending Layer 4 resources.

### Tradeoff

| Option | Sequential order | `--wait` safe | Pure TF/Helm layer split |
|---|---|---|---|
| **Current:** all rriv Helm in Layer 4, config in Layer 5 | Yes | No | Yes |
| **Alternative:** move Vault-dependent Helm releases into Layer 5 | Yes | Yes | No — Layer 5 becomes mixed Helm + Terraform |

Current design follows the original layer taxonomy:

1. security infra — Terraform
2. security services — Helm
3. cloud infra — Terraform
4. services — Helm
5. service configuration — Terraform

Moving `4b` into Layer 5 preserves the numeric layer order but changes the
meaning of Layers 4 and 5:

- Layer 4 becomes “pre-Vault Helm prerequisites” rather than all rriv services.
- Layer 5 becomes a mixed Helm + Terraform phase with internal order: Vault
  config → Vault-dependent Helm releases → Keycloak/OpenFGA config.
- Layer 5 then needs both Kubernetes/Helm access and Terraform/Vault/Keycloak
  credentials, making it less of a pure configuration layer.

## If we revisit this decision

Implementation notes if moving `4b` into Layer 5:

- Keep Helm release names and namespaces unchanged so existing Helm releases
  are adopted rather than recreated.
- Move `rriv-network`, `rriv-keycloak`, and `rriv-chirpstack` releases out of
  `4-services/helmfile.yaml.gotmpl` into a Layer 5 Helmfile (for example
  `5-service-configuration/helm/` or `5-service-configuration/4b-services/`).
- Keep `cert-manager`, `rriv-external-secrets`, `vault-agent-injector`,
  `rriv-external-vault-connect`, and `rriv-ingress-nginx` in Layer 4 so
  `vault-kubernetes-auth` can obtain the `vault-auth-token`.
- Check whether `rriv-openfga` should remain in Layer 4 or move too; it has no
  Vault Agent dependency, but `openfga-config` needs it running.
- Update Layer 4/5 READMEs and root README deployment order; remove the
  “Layer 4 must run without `--wait`” caveat if all Vault-dependent releases
  move.
- Layer 5 execution order becomes: Vault stacks → Helm `4b` (with `--wait`)
  → `keycloak-config` → `openfga-config`.

### Triggers to revisit

- We want CI/one-command setup with `helmfile --wait` health gates.
- Pending Keycloak/ChirpStack pods or cert-manager retries during setup become
  an operational problem.
- We want to reduce manual “wait then verify/re-sync” steps in Layer 4/5.
