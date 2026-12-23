#!/usr/bin/env bash

set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "Usage: $0 <dev|staging|prod>" >&2
  exit 1
fi

ENV="$1"
case "$ENV" in
  dev|staging|prod) ;;
  *)
    echo "Unknown environment: $ENV" >&2
    exit 1
    ;;
esac

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
POLICY_FILE="$ROOT_DIR/policies/terraform-admin.hcl"
INIT_SCRIPT="$SCRIPT_DIR/vault-init.sh"
JOB_FILE="$ROOT_DIR/k8s/vault-init-job.yaml"
KUBE_CONTEXT="${VAULT_KUBE_CONTEXT:-do-sfo2-vault-${ENV}}"
KUBECTL=(kubectl --context "$KUBE_CONTEXT" -n vault)

if [[ "$ENV" == "prod" ]]; then
  VAULT_ADDR="https://vault.rriv.org:8200"
else
  VAULT_ADDR="https://vault.${ENV}.rriv.org:8200"
fi

"${KUBECTL[@]}" get namespace vault >/dev/null 2>&1 || {
  echo "Namespace 'vault' not found in context $KUBE_CONTEXT." >&2
  echo "Apply Layer 1 (1-security-infra/1a + 1b) first." >&2
  exit 1
}

"${KUBECTL[@]}" create configmap vault-init-bootstrap \
  --from-file=vault-init.sh="$INIT_SCRIPT" \
  --from-file=terraform-admin.hcl="$POLICY_FILE" \
  --dry-run=client -o yaml | "${KUBECTL[@]}" apply -f - >/dev/null

"${KUBECTL[@]}" delete job vault-init --ignore-not-found >/dev/null
"${KUBECTL[@]}" apply -f "$JOB_FILE" >/dev/null

print_logs() {
  local pod
  pod="$("${KUBECTL[@]}" get pod -l job-name=vault-init -o jsonpath='{.items[0].metadata.name}' 2>/dev/null || true)"
  if [[ -n "$pod" ]]; then
    "${KUBECTL[@]}" logs "$pod"
  else
    echo "(no vault-init pod found)" >&2
  fi
}

echo "Waiting for vault-init Job to complete..."
if ! "${KUBECTL[@]}" wait --for=condition=complete job/vault-init --timeout=10m; then
  echo "vault-init Job failed; logs:" >&2
  print_logs || true
  exit 1
fi

echo "Vault API: $VAULT_ADDR"
print_logs
echo ""
echo "Save recovery keys/root token in Proton Pass and export the temporary VAULT_TOKEN."
echo "For a fresh 1h token later (without re-running init):"
echo "  $ROOT_DIR/scripts/vault-token.sh $ENV"

answer="n"
if [[ "${AUTO_DELETE:-0}" == "1" ]]; then
  answer="y"
else
  read -r -p "Delete the vault-init Job and its pod logs now? [y/N] " answer || answer="n"
fi

if [[ "$answer" =~ ^[Yy]$ ]]; then
  "${KUBECTL[@]}" delete job vault-init --ignore-not-found >/dev/null
  "${KUBECTL[@]}" delete configmap vault-init-bootstrap --ignore-not-found >/dev/null
  echo "Deleted vault-init Job, pod logs, and bootstrap ConfigMap."
else
  echo "Leaving vault-init logs in place for now. Delete them after saving with:"
  echo "  kubectl --context $KUBE_CONTEXT -n vault delete job vault-init"
  echo "  kubectl --context $KUBE_CONTEXT -n vault delete configmap vault-init-bootstrap"
fi
