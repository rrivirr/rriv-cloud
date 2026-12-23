# Layer 4 — rriv services (rriv cluster Helm phase)

This is the Helm phase for the **rriv app cluster** created by Layer 3. It
replaces the old `01-helm/` directory.

## Releases

- `cert-manager` — CRDs/controller needed by `rriv-network` Certificates and
  `ClusterIssuer`.
- `metrics-server`
- `rriv-external-secrets` — External Secrets Operator + CRDs.
- `vault-agent-injector` — Vault Agent injector in the rriv cluster, pointed at
  the external Vault URL.
- `rriv-external-vault-connect` — creates the `vault-auth` ServiceAccount and
  token in `vault-system`, and the Vault LB service/endpoints.
- `rriv-ingress-nginx`
- `rriv-network` — ClusterIssuer, ExternalSecrets, ClusterSecretStore, ingress,
  and app service accounts. Requires cert-manager and external-secrets CRDs.
- `rriv-keycloak` — Keycloak + webfinger; pods wait for Vault-injected DB creds.
- `rriv-chirpstack` — ChirpStack stack; pods wait for Vault-injected DB creds.
- `rriv-openfga`

`rriv-queue` and `rriv-lorawan-simulator` remain commented out as before.

Not in this layer:
- Infrastructure/Postgres/rriv cluster — Layer 3 (`3-cloud-infra`).
- Vault Helm cluster — Layer 2 (`2-security-services`).
- Vault/Keycloak/OpenFGA Terraform configuration and `rriv-cluster-secrets` —
  Layer 5 (`5-service-configuration/`).
- Application deployments (`rriv-api`, `auth-api`, `data-api`, `web`) remain on
  their CI/GitHub Actions path, after Layer 5.

## Prerequisites

- Layer 3 applied so the rriv cluster exists and its kubeconfig is available.
- `kubectl` context `do-sfo2-rriv-<env>` available (from the Layer 3 rriv
  cluster kubeconfig). Override the Helmfile `kubeContext` in
  `environments/<env>.yaml` if needed.
- Layer 2 Vault cluster running (`vault.<env>.rriv.org:8200` reachable). The
  `external-vault-connect` chart has per-env `externalVaultIP` values; update
  them if the Vault load balancer IP changes.
- `helmfile`, `helm`, `kubectl`.

## Commands

From `rriv-cloud/`:

```bash
cd 4-services
helmfile -e <dev|staging|prod> diff
helmfile -e <dev|staging|prod> apply
```

Do **not** add `--wait` to this phase. Some resources intentionally wait for
Layer 5 Vault configuration (the dependency-cycle decision and alternative are
recorded in [`docs/layer-4-5-vault-dependency.md`](../docs/layer-4-5-vault-dependency.md)):

- Keycloak and ChirpStack pods wait for Vault Agent-injected secrets
  (`keycloak-db-creds`, `chirpstack-db-creds`).
- `rriv-network` ExternalSecrets wait for Vault secrets/roles
  (`digitalocean-dns-api-key`, `timescale-creds`, `services-external-secrets`).
- cert-manager Certificate issuance for `rriv-network` waits for the
  `digitalocean-dns-api-key` secret produced by that ExternalSecret.

Once Layer 5 has run, re-check/refresh the Helm releases and pods.

If External Secrets CRDs are not available, the manual fallback script is in
`4-services/scripts/install-external-secrets-crds.sh`.

## Layer 4 → Layer 5 handoff

Layer 4 creates `vault-system/vault-auth` and the `vault-auth-token` secret via
`rriv-external-vault-connect`. Layer 5's `vault-kubernetes-auth` stack (via its `rriv-cluster-secrets`
module) reads that secret and the Layer 3 rriv cluster kubeconfig to configure
Vault's Kubernetes auth. No Layer 4 Terraform state exists; these are Helm releases in
the rriv cluster.
