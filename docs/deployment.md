# Deployment Methods

This skeleton keeps [`deploy/helm/`](../deploy/helm/) as the **single source of truth** for the application workload, while organizing target-specific tooling under [`deploy/`](../deploy/) alongside a root [`compose.yml`](../compose.yml) for fast local iteration.

## Overview

| Method | Path | Target Environment |
|---|---|---|
| **Podman / Docker Compose** | [`compose.yml`](../compose.yml) | Local workstation / container runtime |
| **Helm Chart** | [`deploy/helm/`](../deploy/helm/) | Kubernetes clusters (and OCI chart source for Quadlet `.kube`) |
| **OpenTofu + Ansible (Proxmox LXC)** | [`deploy/tofu/proxmox/quadlets/`](../deploy/tofu/proxmox/quadlets/) | Self-contained, OCI-publishable Proxmox LXC module with bundled Ansible (`ansible/`) |
| **OpenTofu (Proxmox Native OCI)** | [`deploy/tofu/proxmox/oci/`](../deploy/tofu/proxmox/oci/) | Experimental Proxmox VE 9.1+ native OCI-to-LXC (no Ansible/Podman; single container image) |

---

## 1. Local Container (`compose.yml`)

Use [`compose.yml`](../compose.yml) for rapid local prototyping without a cluster or hypervisor:

```sh
# Start container in detached mode
mise run compose

# Follow logs
mise run logs

# Stop and remove container
mise run down
```

---

## 2. Kubernetes via Helm (`deploy/helm/`)

The Helm chart under [`deploy/helm/`](../deploy/helm/) provides hardened defaults for Kubernetes clusters enforcing the `restricted` Pod Security Standard:

- Parameterized upstream container image (`image:tag`), replica count, and ports.
- Standard Kubernetes Ingress (`networking.k8s.io/v1`).
- Non-root execution (`runAsNonRoot: true`), `RuntimeDefault` seccomp profile, and `ALL` capabilities dropped.
- Control-plane / master node tolerations for compact lab clusters.

```sh
# Lint and render templates
mise run helm-l
mise run helm-t

# Install to current kubectl context
mise run helm-i

# Uninstall release
mise run helm-u
```

For full cluster validation steps, see [Testing & Validation](testing.md).

---

## 3. Proxmox VE LXC via OpenTofu + Ansible + Quadlet `.kube`

> [!WARNING]
> **Proxmox LXC & OCI Deployments May Be Untested:**
> - **Proxmox LXC (`deploy/tofu/proxmox/quadlets/`)** renders `deploy/helm/` into a Podman Quadlet `.kube` unit inside an LXC. If changes are made to the Helm chart or if the chart is not designed specifically for Podman Quadlets, it may not work out of the box and may require some tweaking or corrections.
> - **Proxmox Native OCI (`deploy/tofu/proxmox/oci/`)** relies on native OCI-to-LXC support newly released in Proxmox VE 9.1+. It is experimental, may be untested, and is not guaranteed to work — it is included for experimentation.

Rather than maintaining a duplicate container definition, [`deploy/tofu/proxmox/quadlets/ansible/playbook.yml`](../deploy/tofu/proxmox/quadlets/ansible/playbook.yml) is bundled inside the OpenTofu module so the module can be published as a self-contained OCI artifact to GHCR. It renders `helm_chart_ref` (either an OCI chart URL like `oci://ghcr.io/joeckr/charts/lab-service` or `../../../helm` locally) on the control node (with `ingress.enabled=false`) and deploys it as a native **Podman Quadlet `.kube` unit** (`/etc/containers/systemd/lab-service.kube` + `0600` `/etc/containers/systemd/lab-service.yaml`) on the LXC host.

[`deploy/tofu/proxmox/quadlets/`](../deploy/tofu/proxmox/quadlets/) provisions the unprivileged Proxmox LXC and invokes the Ansible playbook automatically via the `ansible/ansible` provider:

```sh
# 1. Copy example variables and customize
cp deploy/tofu/proxmox/quadlets/terraform.tfvars.example deploy/tofu/proxmox/quadlets/terraform.tfvars

# 2. Export Proxmox API credentials
export PROXMOX_VE_API_TOKEN="user@pam!token-id=token-secret"

# 3. Initialize, validate, plan, and apply (provisions LXC + runs Ansible)
mise run tofu-init
mise run tofu-validate
mise run tofu-plan
mise run tofu-apply

# 4. Tear down when done
mise run tofu-destroy
```

You can also run the bundled Ansible playbook standalone against any existing Linux host or LXC:

```sh
cp deploy/tofu/proxmox/quadlets/ansible/inventory.example.yml deploy/tofu/proxmox/quadlets/ansible/inventory.yml
mise run ansible-check
mise run ansible-deploy
```

See [`docs/gitops.md`](gitops.md) for running both Helm and OpenTofu/Ansible under Flux CD with External Secrets Operator.

---

## Adding Alternative Deployment Methods

To add another deployment method (e.g., another OpenTofu target, Kustomize overlays, or Nomad jobs), create a dedicated directory under `deploy/`:

```text
deploy/
├── helm/
├── tofu/
│   └── proxmox/
│       ├── quadlets/
│       │   └── ansible/
│       └── oci/
└── <new-method>/
```

Document its prerequisites and tasks in `mise.toml`, add any generated artifacts to `.gitignore`, and update this guide.
