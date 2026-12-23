# RRIV Cloud
*Kubernetes infrastructure for rriv's IoT cloud*

Authors: 
- [Kat Leipper](https://github.com/katherinel)

## Prerequesites

- **Proton Pass** - for storing credentials to various accounts
- **DigitalOcean** account access - this is where our cloud lives
- **Tailscale VPN** access - this is the VPN that gatekeeps some of our infrastructure
- **[kubectl](https://kubernetes.io/docs/reference/kubectl/introduction/)** - k8s CLI tool
- **[Helm](https://helm.sh/)** and **[Helmfile](https://helmfile.readthedocs.io/en/latest/#installation)** - Kubernetes templating
- **[Helm Diff Plugin](https://github.com/databus23/helm-diff)** installed:
`helm plugin install https://github.com/databus23/helm-diff`
- [**doctl**](https://github.com/digitalocean/doctl) - CLI tool for DigitalOcean
- **[Terraform](https://developer.hashicorp.com/terraform/install)** - IaC for our multi-cloud environment

## Background
RRIV cloud is set up to use DigitalOcean (DO) for its Chirpstack servers. Its main database is a Postgres managed db, also in DO. There are two k8s clusters for each environment - one for the project, and one for the Vault secrets.

We use helm for configuring the k8s clusters. Additionally, the DO infrastructure is captured in Terraform. The Terraform statefiles live in DO.

AWS is used sparingly. Its main purpose is to act as the guardian of our Vault root token. For this, we have some very basic infrastructure captured in Terraform as well, stored again in DigitalOcean statefiles.

This diagram attempts to show where each piece of infrastructure lives, and where various resources retrieve data/access from.

![rriv network](docs/rriv-network.png)

## How-Tos

There are a handful of resources that have been set up manually. If you are setting up your own project, you will need to create these yourself in your own cloud provider accounts:
- An infrastructure management AWS account (ours is named `rriv`)
- AWS S3 bucket in the `rriv` account for the initial AWS Terraform statefile (see `./00-tf-bootstrap/account-setup/backend.hcl.example`)
- 4 DO Teams linked to the same organization: `rriv-management`, `rriv-dev`, `rriv-staging`, `rriv-prod`
- DO S3 bucket in each of the dev, staging, and prod team accounts - for storing the Terraform statefiles - see the `backend.hcl.example` files in each environment in ./02-tf/environments
- DO S3 bucket access key with read/write/delete on the above S3 buckets (limited scope, and unable to be created with Terraform)

### Deployment order

*This section is under construction :)*

1. `00-tf-bootstrap`: initial terraform that is applied from within this directory to set up AWS resources that then administer the DO resources
2. `1-security-infra`: Layer 1 security infra (shared VPC, Vault cluster, Vault namespaces/secrets). Apply `1a-security-foundation` then `1b-vault-prereqs`.
3. `2-security-services`: Layer 2 Vault cluster Helm phase. After `helmfile -e $ENV apply`, run `2-security-services/scripts/vault-bootstrap.sh $ENV` to initialize Vault and get the temporary Terraform token.
4. `3-cloud-infra`: Layer 3 cloud infra split into `do/` (Postgres, rriv cluster) and `aws/` (Keycloak bootstrap creds, GitHub Actions IAM). Both read only Layer 1a state.
5. `4-services`: Layer 4 rriv cluster Helm phase (cert-manager, external-secrets, vault-agent-injector, external-vault-connect, ingress/network, Keycloak, ChirpStack, OpenFGA). Run without `--wait`; some pods/certs wait for Layer 5.
6. `5-service-configuration`: Layer 5 service configuration. Vault stacks: `vault-policies` → `vault-identities` → `vault-github-actions` → `vault-kubernetes-auth` → `vault-kv-secrets`; then `keycloak-config` → `openfga-config` (see that layer's README).
7. `02-tf/environments/management/{dns,headscale}`: Separate management stacks for DNS and Headscale VPN, applied after Layer 4/5 and prod Keycloak. The old `dev`/`staging`/`prod` roots are legacy outputs-only wrappers; their old `backend.tfstate` is retained until retired.

See [`docs/environment-management.md`](docs/environment-management.md) for how dev/staging/prod share stack code with per-env tfvars, secrets, backends, and state keys, [`docs/restructuring.md`](docs/restructuring.md) for the full before/after architecture and migration summary, and [`docs/migration-existing-infra.md`](docs/migration-existing-infra.md) for the existing-environment migration runbook and state-move helper.

> The Layer 4/5 Vault dependency cycle, why Layer 4 runs without `--wait`, and the alternative of moving Vault-dependent Helm releases into Layer 5 are documented in [`docs/layer-4-5-vault-dependency.md`](docs/layer-4-5-vault-dependency.md).

### First-time setup
In order to get set up with k8s, you must first be able to run the terraform. The tf maintains the k8s cluster itself and everything around it. Helm maintains everything inside the cluster.

1. Open the `.zshrc.example` file and follow the instructions.
2. See the section below on "Applying Terraform changes". The secret tfvars and backend.hcl must be set up.
3. Read below to get authenticated into DigitalOcean. Before you can run kubectl commands, apply Layer 1 (`1-security-infra`) and Layer 3 (`3-cloud-infra`) to generate the vault and rriv kubeconfig files.


### Applying Terraform changes
You will need to set up the following files (copy and alter the `.example` files):

`secrets.auto.tfvars` 
- **DO token:** This is the token that you use to authenticate to DO and apply terraform. See the section "Authenticating into DigitalOcean" on how to create a new PAT. Make sure it has permissions to modify clusters and droplets - you may need to create a new one if it doesn't.
- **Tailscale auth key:** Auth keys are generated by an admin here: https://login.tailscale.com/admin/settings/keys. You can ask an admin to generate a key for you if you are unable to. Save this in your Proton Pass personal vault.
- **ssh fingerprint:** Create an ssh key locally: `ssh-keygen -t ed25519 -C "your_email@rriv.org"`. Go to the [Security](https://cloud.digitalocean.com/account/security?i=b5a1b2) section of the Settings page of the rriv account in DO, and add your key. Copy the fingerprint.

`backend.hcl`
- **DO bucket & key:** Get these from a project admin.
- **DO access key & secret key:** Create an access key in the [Access Keys](https://cloud.digitalocean.com/spaces/access_keys) section of the Spaces Object Storage in DO. Save this in your Proton Pass personal vault.

To apply Terraform changes, use the commands in each layer's README:

- `1-security-infra/README.md` — Layer 1 (`1a-security-foundation`, `1b-vault-prereqs`)
- `3-cloud-infra/README.md` — Layer 3 cloud infra
- `5-service-configuration/README.md` — Layer 5 (`vault-policies`, `vault-identities`, `vault-github-actions`, `vault-kubernetes-auth`, `vault-kv-secrets`, `keycloak-config`, `openfga-config`)

The old `dev`/`staging`/`prod` directories under `02-tf/environments/` are now legacy outputs-only wrappers (no managed resources) that read the layer remote states. `02-tf/environments/management/` is split into `dns/` and `headscale/` stacks and should be applied after the layers and after the prod Keycloak configuration.

#### Debugging "Unauthorized Resource" Terraform Errors
If you get this error on the Kubernetes resources, re-apply the relevant Layer 1 (`1a-security-foundation`) or Layer 3 (`3-cloud-infra`) stack to regenerate the kubeconfig, then re-run the dependent stack.

### Authenticating into DigitalOcean
The first time you authenticate, you will need to set up DigitalOcean's CLI, `doctl`. See DO's documentation for using the package manager of your choice.

Log in to DO on the web. Go to the [API tokens page](https://cloud.digitalocean.com/account/api/tokens) and create a new **Personal Access Token**. Give it an expiration of 90 days (for security purposes, we don't want to create forever tokens). Give it full access, as you will need to be able to touch most different kinds of resources in order to develop in DO. **Save** the PAT in your personal Proton Pass vault.

With the PAT copied, run `doctl auth init --context rriv-dev`. Paste in the token. You will need to come back and do this step with each team (account) you plan to develop in.

Now run: `doctl kubernetes cluster list`. You should see the rriv-dev cluster and the vault-dev clusters.

You should now be able to run `kubectl get no` and see the DO droplets.

### Applying k8s changes
Changes to the k8s yaml configurations must be applied using the `helmfile` command.

**Vault cluster (Layer 2):**
```bash
cd 2-security-services
helmfile -e dev diff
helmfile -e dev apply
```

**rriv cluster (Layer 4):**
```bash
cd 4-services
helmfile -e dev diff
helmfile -e dev apply
```

Do not use `--wait` for Layer 4; Keycloak/ChirpStack pods and some cert-manager/ExternalSecret resources may wait for Layer 5 Vault configuration.

To target a specific module using release name in the helmfile gotmpl: `helmfile -e dev apply --selector name=rriv-chirpstack`


## Chirpstack k8s
The k8s files were generated from [this](https://github.com/chirpstack/chirpstack-docker) chirpstack-docker project.

The Chirpstack Gateway Bridge receives packets from LoRaWAN devices in the field. Currently we are hardcoded to a single channel plan, us915_1. In order to use multiple channel plans, we need to run separate gateway bridges with their own ClusterIp services, and route to them behind an nginx loadbalancer.

### Credentials
Admin credentials are stored in ProtonPass. Have an admin create an account for you.

## Vault
Hashicorp Vault is installed in a separate k8s cluster. To switch over:
```
kubectl config get-contexts
kubectl config use-context <vault-context-name>
```
This should update the current cluster to be the one containing Vault.

The Vault cluster is managed separately by Layer 2 in `2-security-services/`. It has its own Helmfile, charts, and environment files, and points at the `do-sfo2-vault-<env>` kube context.

### Initial setup

Prerequisite: Layer 1 (`1-security-infra/1a-security-foundation` then `1b-vault-prereqs`) must be applied first. Layer 1b owns the `vault`/`cert-manager` namespaces and the Vault K8s secrets.

From `2-security-services/`:
```bash
helmfile -e $ENV diff
helmfile -e $ENV apply
./scripts/vault-bootstrap.sh $ENV
```

The bootstrap script runs an idempotent Kubernetes Job that initializes Vault, waits for AWS KMS auto-unseal, prints the recovery keys and initial root token **once**, writes the `terraform-admin` policy, and prints a 1-hour `terraform-admin` token (`export VAULT_TOKEN=...`).

**Immediately save the recovery keys and root token in Proton Pass.** The script then offers to delete the Job and its pod logs so those values are not left in Kubernetes. The temporary Terraform token is not stored in Kubernetes or AWS.

The bootstrap token expires after 1 hour. To create a fresh token later, use the root token from Proton Pass:
```bash
2-security-services/scripts/vault-token.sh $ENV
```

Vault auto-unseals via AWS KMS, including after pod restarts. No manual unsealing is needed after initialization.

### How it works

The Vault agent injects secrets into pods that are specified via annotations. For an example of this, look at the Chirpstack deployment file. Secrets are injected into `/vault/secrets/credentials`, then used by the container. This centralizes secrets across cloud resources and keeps them out of plaintext k8s.

The secrets needed by Chirpstack are:
```
POSTGRES_CONN_STRING        # Chirpstack's database connection string
PG_INTEGRATION_CONN_STRING  # The TimescaleDB database that Chirpstack pipes data into
```
### Command line

Install the CLI tool via the package manager of your choice: https://developer.hashicorp.com/vault/install

With your kubectl context set to the Vault cluster (see above), forward traffic to localhost:
```
kubectl port-forward svc/vault -n vault 8200:8200
```
In another terminal:
```
export VAULT_ADDR=http://localhost:8200
vault secrets list
```

## Metrics Server
Installed with: `kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml`


## Queue
The message queue uses [nats](https://docs.nats.io/running-a-nats-service/nats-kubernetes). 

TBD: Might need to create the PVC manually with the pvc.yml file.

Modify the consumers in jetstream.yaml as desired. For more info: https://github.com/nats-io/k8s/blob/main/helm/charts/nack/README.md.

To test the sending and receiving of messages:
```
# Run nats-box which includes the NATS management utilities:
kubectl exec -it deploy/nats-box -- /bin/sh -l

# Publish a couple of messages
$ nats req orders.received "order 1"
$ nats req orders.received "order 2"

# Pull first message.
$ nats consumer next mystream my-pull-consumer

# Subscribe to the message stream:
$ nats sub my-push-consumer.orders
```


## Keycloak
Keycloak is used as an identity provider throughout the project. Its purpose is twofold:
1. Authenticate end users who wish to use the rriv monitoring software.
2. Act as an IDP for the VPN, which gates access to certain private backend services, (such as Vault).

Once you have applied the Layer 5 Vault stacks (`vault-kubernetes-auth` and `vault-kv-secrets`) and the Layer 4 Helm phase, you are ready to log in to keycloak. You may need to also do a helm apply/sync again, in case the certs aren't working yet:
`cd 4-services && helmfile -e $ENV sync --selector name=rriv-network`

1. To use keycloak, you must first log in with the `keycloak_username`/`keycloak_password` credentials that are stored in Vault in the `<$ENV>-keycloak-creds` secret. Use these to log in and manually create in the UI a new Client with service accounts activated. 
2. You can leave "OpenID Connect" selected. 
3. Give the client the name "terraform". 
4. Turn on "Client Authentication" and make sure that the following are checked: "OAuth 2.0 Device Authorization Grant", "Direct access grants", and "Service accounts roles". Root URL and Home URL should be set: "https://auth.<$ENV>.rriv.org" or "https://auth.rriv.org" for prod. 
5. Put the credentials in your local secrets file so that terraform can use it to create a "rriv-beta" realm. 
6. Under the "Service accounts roles" tab, select "Assign role" > "Filter by realm roles" > select "admin" > Save. 
From here, once you have applied the keycloak module terraform, you can log in and create users.

## Terraform
You must authenticate with DO and AWS before running terraform. Use `doctl` to authenticate to DO.

For AWS, you need an SSO user. After logging in, you will have the option to retrieve access/secret keys. Paste these into your terminal and run `aws sts get-caller-identity` to verify that you are logged in as a user with an admin role.

### A note about the kubernets cluster resource node_size variable
To update the node_size variable in the k8s-cluster module, you must NOT allow the cluster to be destroyed. This is a shortcoming of the current setup. Upgrade each node one at a time to the new size, and change the node_size value to reflect the changes when you are done. Vault data is persisted in k8s persistent volumes, but currently, they will be destroyed if the entire cluster is destroyed. Having the nodes come back up one at a time ensures that there is always a leader node that can pass the data along.
