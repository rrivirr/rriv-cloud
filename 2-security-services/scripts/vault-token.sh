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
POLICY_FILE="$SCRIPT_DIR/../policies/terraform-admin.hcl"

if [[ -z "${VAULT_ADDR:-}" ]]; then
  if [[ "$ENV" == "prod" ]]; then
    VAULT_ADDR="https://vault.rriv.org:8200"
  else
    VAULT_ADDR="https://vault.${ENV}.rriv.org:8200"
  fi
fi

export VAULT_ADDR
export VAULT_SKIP_VERIFY="${VAULT_SKIP_VERIFY:-true}"

echo "Vault address: $VAULT_ADDR"
read -r -s -p "Enter your Vault ROOT token (from Proton Pass): " VAULT_ROOT_TOKEN
echo ""
if [[ -z "$VAULT_ROOT_TOKEN" ]]; then
  echo "No root token supplied." >&2
  exit 1
fi

VAULT_TOKEN="$VAULT_ROOT_TOKEN" vault policy write terraform-admin "$POLICY_FILE"
terraform_token="$(VAULT_TOKEN="$VAULT_ROOT_TOKEN" vault token create -policy=terraform-admin -ttl=1h -format=json | tr -d '\n' | sed -n 's/.*"client_token"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')"
if [[ -z "$terraform_token" ]]; then
  echo "Could not create the temporary terraform-admin token." >&2
  exit 1
fi

echo ""
echo "Temporary Terraform token created (1 hour, policy terraform-admin):"
echo "export VAULT_ADDR=$VAULT_ADDR"
echo "export VAULT_TOKEN=$terraform_token"
echo ""
echo "Store the root token only in Proton Pass; nothing was written to disk."
