# Management account(s) Terraform

The management environment is outside the five per-app layers. It is split into
two independent stacks:

| Stack | State key | Owns |
|---|---|---|
| `dns/` | `management-dns.tfstate` | Load balancer IP lookups for dev/staging/prod + DNS records for `rriv.org` |
| `headscale/` | `management-headscale.tfstate` | Management VPC + Headscale VPN / OIDC setup |

Both stacks use the `rriv-cloud-management` Spaces bucket and the same
out-of-repo `secrets-management.tfvars` file (extra variables are ignored with
warnings by Terraform). The old `backend.tfstate` is retained until retired.

## First-time setup

You will need a secrets file, just as you do with the other accounts. Note that
the dev, staging, and prod `do_token` values for DNS should be scoped narrowly:

- In each environment DO account, go to API → Personal Access Token → Generate New Token.
- Call it something like `rriv-management-lb-ips` and give it no expiration.
- Add `loadbalancers: Read`.
- It will say you must add some dependent permissions; click Add and generate the token.
- Copy the token into the management secrets file.
- Do this for each environment.

This gives the management account permission to look in each environment and
get the IPs of the load balancers, so it can assign DNS records accordingly.

Create `envs/backend-management.hcl` from `envs/backend-management.hcl.example`
with the Spaces keys for the `rriv-cloud-management` bucket (gitignored).

## Applying changes

DNS/LB IP changes:

```bash
cd 02-tf/environments/management/dns
terraform init \
  -backend-config=../../../../envs/backend-management.hcl \
  -backend-config=key=management-dns.tfstate
terraform apply \
  -var-file=../../../../../rriv-cloud-secrets/secrets-management.tfvars
```

Headscale changes:

```bash
cd 02-tf/environments/management/headscale
terraform init \
  -backend-config=../../../../envs/backend-management.hcl \
  -backend-config=key=management-headscale.tfstate
terraform apply \
  -var-file=../../../../../rriv-cloud-secrets/secrets-management.tfvars
```

The management DNS stack should be applied **only after** the Layer 4 Helm
releases (and the relevant Layer 5 configuration) exist, because the load
balancers need to exist for the IP lookups.

Headscale must also run **after** the prod Keycloak configuration. The Keycloak
configuration creates the OIDC client ID and secret that Headscale needs; copy
those values into `secrets-management.tfvars` outside this repo.

## Migrating from the old management state

Back up the old state (`terraform state pull > backup-management.tfstate` in the
old management root), then move state into the two new state files:

| New state | Old address |
|---|---|
| `management-dns.tfstate` | `module.do_sfo2_lb_ips_dev`, `module.do_sfo2_lb_ips_staging`, `module.do_sfo2_lb_ips_prod` |
| `management-dns.tfstate` | `module.do_sfo2_dns_dev`, `module.do_sfo2_dns_staging`, `module.do_sfo2_dns_prod` |
| `management-headscale.tfstate` | `module.management_do_sfo2_vpc`, `module.do_sfo2_headscale` |

Use `terraform state mv -state=<old>.tfstate -state-out=<new>.tfstate` with
locally pulled copies, then push both states back. The old
`rriv-cloud-management/backend.tfstate` remains empty/legacy and can be retired
later.
