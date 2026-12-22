#!/bin/sh
# Runs inside the vault cluster as a Kubernetes Job.
# Idempotently initializes Vault, writes the terraform-admin policy, and on
# first init prints the recovery keys/root token plus a temporary 1h token.
set -eu

VAULT_ADDR="${VAULT_ADDR:-https://rriv-vault-0.rriv-vault-internal:8200}"
export VAULT_ADDR
POLICY_FILE="${POLICY_FILE:-/bootstrap/terraform-admin.hcl}"

if [ ! -f "$POLICY_FILE" ]; then
  echo "Missing terraform-admin policy at $POLICY_FILE"
  exit 1
fi

echo "Waiting for Vault API at $VAULT_ADDR..."
attempts=0
status_json=""
while [ "$attempts" -lt 60 ]; do
  status_json="$(vault status -format=json 2>&1 || true)"
  if printf '%s' "$status_json" | grep -q '"initialized"'; then
    break
  fi
  attempts=$((attempts + 1))
  sleep 5
done

if ! printf '%s' "$status_json" | grep -q '"initialized"'; then
  echo "Vault API did not become reachable at $VAULT_ADDR"
  printf '%s\n' "$status_json"
  exit 1
fi

if printf '%s' "$status_json" | grep -Eq '"initialized"[[:space:]]*:[[:space:]]*true'; then
  echo "Vault is already initialized."
  echo "Waiting for Vault to be unsealed via AWS KMS auto-unseal..."
  unseal_attempts=0
  while [ "$unseal_attempts" -lt 60 ]; do
    if vault status >/dev/null 2>&1; then
      echo "Vault is already initialized and unsealed."
      echo "No root token was supplied to this Job, so no new terraform-admin token was created."
      echo "To create a fresh 1h token, run 2-security-services/scripts/vault-token.sh <env> using the root token from Proton Pass."
      exit 0
    fi
    unseal_attempts=$((unseal_attempts + 1))
    sleep 2
  done
  echo "Vault is initialized but did not become unsealed. Check the AWS KMS auto-unseal configuration."
  vault status || true
  exit 1
fi

echo "Vault is not initialized. Running 'vault operator init'..."
init_output="$(vault operator init)"
printf '%s\n' "$init_output"

root_token="$(printf '%s\n' "$init_output" | awk '/Initial Root Token:/ {print $4; exit}')"
if [ -z "$root_token" ]; then
  echo "Could not parse the initial root token from operator init output."
  exit 1
fi

echo "Waiting for Vault to become unsealed via AWS KMS auto-unseal..."
unseal_attempts=0
while [ "$unseal_attempts" -lt 60 ]; do
  if vault status >/dev/null 2>&1; then
    break
  fi
  unseal_attempts=$((unseal_attempts + 1))
  sleep 2
done
if ! vault status >/dev/null 2>&1; then
  echo "Vault did not become unsealed. Check the AWS KMS auto-unseal configuration."
  vault status || true
  exit 1
fi

export VAULT_TOKEN="$root_token"
vault policy write terraform-admin "$POLICY_FILE"

terraform_token="$(vault token create -policy=terraform-admin -ttl=1h -format=json | tr -d '\n' | sed -n 's/.*"client_token"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')"
if [ -z "$terraform_token" ]; then
  echo "Could not create the temporary terraform-admin token."
  exit 1
fi
unset VAULT_TOKEN

echo ""
echo "============================================================"
echo "VAULT BOOTSTRAP COMPLETE"
echo "1. Save the recovery keys and initial root token above in Proton Pass now."
echo "2. Export the temporary Terraform token (1 hour, terraform-admin):"
echo "   export VAULT_TOKEN=$terraform_token"
echo "3. This job's logs contain secrets; delete the vault-init Job after saving."
echo "============================================================"
