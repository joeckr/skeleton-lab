# GitOps with Flux CD, `tofu-controller`, `ansible-pull`, and External Secrets

This skeleton is designed so **Flux CD** reconciles your infrastructure and Kubernetes workloads, while **`ansible-pull` + Podman Quadlets** keep Proxmox LXC applications continuously up to date from GitHub and container registries:

- **Kubernetes (`deploy/helm/`)** — Reconciled via Flux `HelmRelease`.
- **Proxmox VE LXC Day-1 & Secrets (`deploy/tofu/proxmox/lxc/`)** — Reconciled directly from Git via Flux [`tofu-controller`](https://github.com/flux-iac/tofu-controller) using the **stock minimal `tf-runner` image** (no custom Ansible/Helm runner image required).
- **Proxmox VE LXC Day-2 App Updates (`deploy/ansible/` + `deploy/quadlets/`)** — Reconciled inside the LXC by `ansible-pull.timer` pulling directly from GitHub, plus `podman-auto-update.timer` pulling new OCI image digests.
- **Secrets (Both Targets)** — Synced from your secret store into Kubernetes `Secret` objects by **External Secrets Operator (ESO)**.

```text
Git Repo (main)
  ├── deploy/helm/       ──> Flux HelmRelease ──> K8s Pod (mounts ESO Secret via existingSecret)
  ├── deploy/tofu/       ──> Flux tofu-controller (stock tf-runner)
  │     └── bpg/proxmox  ──> Provisions Proxmox LXC + bootstraps ansible-pull.timer + 0600 secrets .env
  │                            ▲
  │ External Secrets ──> ESO ──┘ (Proxmox token, Day-1 SSH key, app_secrets)
  │
  └── deploy/quadlets/ + deploy/ansible/
        └── Pulled periodically by ansible-pull.timer INSIDE the LXC ──> /etc/containers/systemd/
              └── podman-auto-update.timer pulls newer container image digests automatically
```

---

## 1. Syncing Secrets with External Secrets Operator (ESO)

Create `ExternalSecret` resources in your Flux cluster repo to materialize Kubernetes `Secret` objects:

1. **Proxmox API token** (`proxmox-credentials`) — contains key `proxmox_api_token`.
2. **Day-1 SSH private key** (`lab-service-ssh-key`) — contains key `id_ed25519` (mounted read-only at `/etc/ssh-key/id_ed25519` into the `tofu-controller` runner pod for Day-1 bootstrap and secret rotations).
3. **Application secrets** (`lab-service-secrets` / `lab-service-tofu-secrets`):
   - Used directly by Helm on Kubernetes via `secret.existingSecret: lab-service-secrets`.
   - Passed to OpenTofu as a JSON-encoded map in key `app_secrets` so OpenTofu writes `/etc/containers/systemd/<hostname>.env` (`0600`) on the LXC, which `ansible-pull` automatically wires via `/etc/containers/systemd/<hostname>.container.d/10-secrets.conf`.

Example `ExternalSecret` for `app_secrets` (JSON map for `tofu-controller` `varsFrom`):

```yaml
apiVersion: external-secrets.io/v1beta1
kind: ExternalSecret
metadata:
  name: lab-service-tofu-secrets
  namespace: flux-system
spec:
  refreshInterval: 1h
  secretStoreRef:
    name: cluster-secret-store
    kind: ClusterSecretStore
  target:
    name: lab-service-tofu-secrets
    template:
      data:
        # Maps directly to OpenTofu `variable "app_secrets"` (map(string)) via varsFrom
        app_secrets: |
          {{ dict "API_KEY" .api_key "DB_PASSWORD" .db_password | toJson }}
  data:
    - secretKey: api_key
      remoteRef:
        key: lab-service/config
        property: api_key
    - secretKey: db_password
      remoteRef:
        key: lab-service/config
        property: db_password
```

---

## 2. Reconciling Proxmox LXC via Flux `tofu-controller`

Point a Flux `Terraform` custom resource at `./deploy/tofu/proxmox/lxc` using the standard `tofu-controller` runner image:

```yaml
apiVersion: infra.contrib.fluxcd.io/v1alpha2
kind: Terraform
metadata:
  name: lab-service-lxc
  namespace: flux-system
spec:
  interval: 15m
  approvePlan: auto
  path: ./deploy/tofu/proxmox/lxc
  sourceRef:
    kind: GitRepository
    name: lab-service
    namespace: flux-system

  # Mount the ESO-managed SSH private key for Day-1 bootstrap & secret updates
  runnerPodTemplate:
    spec:
      volumes:
        - name: ssh-key
          secret:
            secretName: lab-service-ssh-key
            defaultMode: 0400
      volumeMounts:
        - name: ssh-key
          mountPath: /etc/ssh-key
          readOnly: true

  # Non-sensitive configuration
  vars:
    - name: proxmox_endpoint
      value: "https://pve.example.com:8006/"
    - name: node_name
      value: "pve"
    - name: hostname
      value: "lab-service"
    - name: template_file_id
      value: "local:vztmpl/debian-13-standard_13.1-2_amd64.tar.zst"
    - name: ipv4_address
      value: "192.168.1.50/24"
    - name: ipv4_gateway
      value: "192.168.1.1"
    - name: ssh_public_keys
      value:
        - "ssh-ed25519 AAAA... flux-tofu-runner"
    - name: enable_ansible_pull
      value: true
    - name: git_repo_url
      value: "https://github.com/joeckr/skeleton-lab.git"
    - name: git_branch
      value: "main"
    - name: ansible_pull_interval
      value: "15m"
    - name: ssh_private_key_file
      value: "/etc/ssh-key/id_ed25519"

  # Sensitive inputs injected from ESO-managed Kubernetes Secrets
  varsFrom:
    - kind: Secret
      name: proxmox-credentials       # supplies `proxmox_api_token`
    - kind: Secret
      name: lab-service-tofu-secrets  # supplies `app_secrets`
```

### How Updates Flow Automatically

1. **Quadlet or Ansible change pushed to GitHub** (`deploy/quadlets/*` or `deploy/ansible/playbook.yml`):
   - `ansible-pull.timer` inside the LXC pulls the latest commit on `git_branch`, copies updated Quadlet units into `/etc/containers/systemd/`, and reloads/restarts `lab-service` — no `tofu apply` or inbound SSH needed.
2. **Secret rotation in ESO**:
   - ESO updates the Kubernetes `Secret` → `tofu-controller` detects `app_secrets_hash` changed → re-writes `0600` `/etc/containers/systemd/<hostname>.env` and triggers `ansible-pull.service` to restart `lab-service`.
3. **Container image updates**:
   - Handled automatically on the LXC by `podman-auto-update.timer` (`AutoUpdate=registry`) with automatic rollback if the healthcheck fails.

---

## 3. Reconciling Kubernetes via Flux `HelmRelease`

For Kubernetes clusters, point a Flux `HelmRelease` at the published OCI chart from GHCR (built from `deploy/helm/`) and reference the ESO-managed `Secret` via `secret.existingSecret`:

```yaml
apiVersion: helm.toolkit.fluxcd.io/v2
kind: HelmRelease
metadata:
  name: lab-service
  namespace: default
spec:
  interval: 15m
  chartRef:
    kind: OCIRepository
    name: lab-service
    namespace: flux-system
  values:
    secret:
      create: false
      existingSecret: lab-service-secrets
```
