#!/usr/bin/env python3
"""Move state from the pre-restructure rriv-cloud roots into the 5-layer stacks.

Operates only on local pulled Terraform state files. It does not run init,
plan, apply, or push. Use a dry run first:

    ./scripts/migrate-existing-state.py \
        --env dev \
        --old-state /tmp/rriv-migration/dev/backend.tfstate \
        --out-dir /tmp/rriv-migration/dev/states

Then repeat with --apply. For the management environment use --management
instead of --env.
"""

from __future__ import annotations

import argparse
import shutil
import subprocess
import sys
from collections import defaultdict
from datetime import datetime
from pathlib import Path
from typing import Callable

STATE_FILES = {
    "1a": "1-security-foundation.tfstate",
    "1b": "1-vault-prereqs.tfstate",
    "3do": "3-cloud-infra-do.tfstate",
    "3aws": "3-cloud-infra-aws.tfstate",
    "policies": "5-vault-policies.tfstate",
    "identities": "5-vault-identities.tfstate",
    "github_actions": "5-vault-github-actions.tfstate",
    "kubernetes_auth": "5-vault-kubernetes-auth.tfstate",
    "kv_secrets": "5-vault-kv-secrets.tfstate",
    "keycloak": "5-keycloak-config.tfstate",
    "openfga": "5-openfga-config.tfstate",
    "management_dns": "management-dns.tfstate",
    "management_headscale": "management-headscale.tfstate",
}


def state_list(terraform: str, state_file: Path) -> list[str]:
    result = subprocess.run(
        [terraform, "state", "list", "-state", str(state_file)],
        capture_output=True,
        text=True,
    )
    if result.returncode != 0:
        sys.stderr.write(result.stderr)
        raise SystemExit(f"terraform state list failed for {state_file}")
    return [line.strip() for line in result.stdout.splitlines() if line.strip()]


def classify_vault_address(rest: str) -> tuple[str, str]:
    """Classify an address inside the old module.<env>_vault_sfo2 module."""
    if rest.startswith("vault_policy.firmware_signing_policy"):
        return "github_actions", "module.github_actions."
    if rest.startswith(("vault_jwt_auth_backend.", "vault_jwt_auth_backend_role.")):
        return "github_actions", "module.github_actions."
    if rest.startswith("vault_policy."):
        return "policies", "module.policies."
    if rest.startswith(
        (
            "vault_identity_entity.",
            "vault_identity_entity_alias.",
            "vault_generic_endpoint.",
            "random_password.",
        )
    ) or rest.startswith("vault_auth_backend.userpass"):
        return "identities", "module.identities."
    if rest.startswith(
        (
            "vault_auth_backend.kubernetes_rriv",
            "vault_kubernetes_auth_backend_config.",
            "vault_kubernetes_auth_backend_role.",
        )
    ):
        return "kubernetes_auth", "module.kubernetes_auth."
    if rest.startswith(("vault_mount.", "vault_kv_secret_v2.")):
        return "kv_secrets", "module.kv_secrets."
    raise ValueError(f"Unclassified Vault resource address suffix: {rest}")


def make_env_mapper(env: str) -> Callable[[str], tuple[str, str | None, str | None]]:
    simple_prefixes = [
        (f"module.{env}_do_sfo2_vpc.", "1a", "module.vpc."),
        (f"module.{env}_aws_us-west-1_vault.", "1a", "module.vault_iam."),
        (f"module.{env}_aws_us-west-1_do_api_key.", "1a", "module.do_api_key."),
        (f"module.{env}_do_sfo2_k8s_vault_cluster.", "1a", "module.vault_cluster."),
        (f"module.{env}_k8s_sfo2_vault_cluster_secrets.", "1b", "module.vault_cluster_secrets."),
        (f"module.{env}_do_sfo2_postgresdb.", "3do", "module.postgresdb."),
        (f"module.{env}_do_sfo2_k8s_rriv_cluster.", "3do", "module.rriv_cluster."),
        (f"module.{env}_aws_us-west-1_keycloak_bootstrap_creds.", "3aws", "module.keycloak_bootstrap_creds."),
        (f"module.{env}_k8s_sfo2_rriv_cluster_secrets.", "kubernetes_auth", "module.rriv_cluster_secrets."),
        (f"module.{env}_keycloak_sfo2.", "keycloak", "module.keycloak_config."),
        (f"module.{env}_openfga.", "openfga", "module.openfga_config."),
    ]

    def mapper(address: str) -> tuple[str, str | None, str | None]:
        if address.startswith(f"module.{env}_helm_setup."):
            return ("remove", None, None)

        for old_prefix, state_key, new_prefix in simple_prefixes:
            if address.startswith(old_prefix):
                return ("move", state_key, new_prefix + address[len(old_prefix):])

        gh_prefix = f"module.{env}_aws_us-west-1_github_actions."
        if address.startswith(gh_prefix):
            if env == "prod":
                raise ValueError(
                    "Old prod state contains module "
                    f"{env}_aws_us-west-1_github_actions, but the new prod AWS stack "
                    "has enable_github_actions=false. Resolve this before migrating."
                )
            return ("move", "3aws", "module.github_actions[0]." + address[len(gh_prefix):])

        vault_prefix = f"module.{env}_vault_sfo2."
        if address.startswith(vault_prefix):
            rest = address[len(vault_prefix):]
            state_key, new_prefix = classify_vault_address(rest)
            return ("move", state_key, new_prefix + rest)

        raise ValueError(f"No migration mapping for address: {address}")

    return mapper


def make_management_mapper() -> Callable[[str], tuple[str, str | None, str | None]]:
    def mapper(address: str) -> tuple[str, str | None, str | None]:
        if address.startswith(("module.do_sfo2_lb_ips_", "module.do_sfo2_dns_")):
            return ("move", "management_dns", address)
        if address.startswith(("module.management_do_sfo2_vpc.", "module.do_sfo2_headscale.")):
            return ("move", "management_headscale", address)
        raise ValueError(f"No management migration mapping for address: {address}")

    return mapper


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    target = parser.add_mutually_exclusive_group(required=True)
    target.add_argument("--env", choices=["dev", "staging", "prod"], help="Application environment to migrate")
    target.add_argument("--management", action="store_true", help="Migrate the old management environment")
    parser.add_argument("--old-state", required=True, type=Path, help="Pulled old Terraform state file")
    parser.add_argument("--out-dir", required=True, type=Path, help="Directory for new per-stack local state files")
    parser.add_argument("--terraform", default="terraform", help="Terraform binary (default: terraform)")
    parser.add_argument("--apply", action="store_true", help="Execute the moves; default is a dry run")
    args = parser.parse_args()

    if not args.old_state.is_file():
        raise SystemExit(f"Old state file not found: {args.old_state}")

    mapper = make_management_mapper() if args.management else make_env_mapper(args.env)
    addresses = state_list(args.terraform, args.old_state)

    moves: list[tuple[str, str, str]] = []  # old, state_key, new
    removes: list[str] = []
    unmapped: list[tuple[str, str]] = []
    for address in addresses:
        try:
            action, state_key, new_address = mapper(address)
        except ValueError as exc:
            unmapped.append((address, str(exc)))
            continue
        if action == "remove":
            removes.append(address)
        else:
            assert state_key is not None and new_address is not None
            moves.append((address, state_key, new_address))

    if unmapped:
        for address, reason in unmapped:
            sys.stderr.write(f"UNMAPPED: {address}\n  {reason}\n")
        raise SystemExit("Refusing to continue: unmapped state addresses exist.")

    by_state: dict[str, list[tuple[str, str]]] = defaultdict(list)
    for old, key, new in moves:
        by_state[key].append((old, new))

    print(f"Old state: {args.old_state}")
    print(f"Resources found: {len(addresses)}")
    for key in sorted(by_state):
        print(f"\n{STATE_FILES[key]} ({len(by_state[key])} resources)")
        for old, new in by_state[key]:
            print(f"  {old}  ->  {new}")
    if removes:
        print(f"\nRemoved from old state ({len(removes)}):")
        for old in removes:
            print(f"  {old}")

    if not args.apply:
        print("\nDry run only. Re-run with --apply to perform the moves.")
        return

    args.out_dir.mkdir(parents=True, exist_ok=True)
    timestamp = datetime.now().strftime("%Y%m%d-%H%M%S")
    backup = args.out_dir / f"backup-old-state-{timestamp}.tfstate"
    shutil.copy2(args.old_state, backup)
    print(f"\nBackup of old state: {backup}")

    for old, key, new in moves:
        target = args.out_dir / STATE_FILES[key]
        if target.exists() and target.stat().st_size == 0:
            target.unlink()
        print(f"\nMOVE {old} -> {new} [{target.name}]")
        result = subprocess.run(
            [args.terraform, "state", "mv", "-state", str(args.old_state), "-state-out", str(target), old, new],
            capture_output=True,
            text=True,
        )
        if result.stdout:
            sys.stdout.write(result.stdout)
        if result.returncode != 0:
            sys.stderr.write(result.stderr)
            raise SystemExit(f"State move failed; old state backup is at {backup}")
    for old in removes:
        print(f"\nREMOVE {old}")
        result = subprocess.run(
            [args.terraform, "state", "rm", "-state", str(args.old_state), old],
            capture_output=True,
            text=True,
        )
        if result.stdout:
            sys.stdout.write(result.stdout)
        if result.returncode != 0:
            sys.stderr.write(result.stderr)
            raise SystemExit(f"State removal failed; old state backup is at {backup}")

    remaining = state_list(args.terraform, args.old_state)
    if remaining:
        print("\nResources still in old state:", file=sys.stderr)
        for address in remaining:
            print(f"  {address}", file=sys.stderr)
        raise SystemExit("Migration incomplete: old state still contains resources.")

    for key, items in sorted(by_state.items()):
        target = args.out_dir / STATE_FILES[key]
        present = set(state_list(args.terraform, target))
        missing = [new for _, new in items if new not in present]
        if missing:
            print(f"Missing target resources in {target}:", file=sys.stderr)
            for address in missing:
                print(f"  {address}", file=sys.stderr)
            raise SystemExit("Post-move verification failed.")

    print("\nMigration of local state files completed and verified.")
    print("Next: import namespaces into the 1b state, push each new state, and run terraform plan before apply.")


if __name__ == "__main__":
    main()
