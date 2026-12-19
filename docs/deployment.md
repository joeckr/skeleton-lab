# Deployment Methods

This skeleton organizes deployment targets under [`deploy/`](../deploy/) alongside a root [`compose.yml`](../compose.yml) for fast local iteration.

## Overview

| Method | Path | Target Environment |
|---|---|---|
| **Podman / Docker Compose** | [`compose.yml`](../compose.yml) | Local workstation / container runtime |
| **Helm Chart** | [`deploy/helm/`](../deploy/helm/) | Kubernetes clusters |
| **Podman Quadlets** | [`deploy/quadlets/`](../deploy/quadlets/) | Native systemd container/volume manifests (`AutoUpdate=registry`) |
| **Ansible Pull** | [`deploy/ansible/`](../deploy/ansible/) | Pull-based playbook run inside the LXC via `ansible-pull` |
| **OpenTofu (Proxmox FCOS)** | [`deploy/tofu/proxmox/fcos/`](../deploy/tofu/proxmox/fcos/) | Fedora CoreOS VM using native Ignition to bootstrap `ansible-pull` + Quadlets |
| **OpenTofu (Proxmox LXC)** | [`deploy/tofu/proxmox/lxc/`](../deploy/tofu/proxmox/lxc/) | Proxmox LXC module that bootstraps `ansible-pull` on Day 1 |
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
- Non-root execution (`runAsNonRoot: true`), `readOnlyRootFilesystem: true`, `RuntimeDefault` seccomp profile, and `ALL` capabilities dropped.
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

## 3. Proxmox VE LXC via OpenTofu + `ansible-pull` + Native Quadlets

This target separates Day-1 infrastructure provisioning from Day-2 application updates across three clean layers:

1. **Day 1 — OpenTofu ([`deploy/tofu/proxmox/lxc/`](../deploy/tofu/proxmox/lxc/))**: Provisions the unprivileged Debian 13+ LXC, installs `git` and `ansible`, writes optional `app_secrets` to `/etc/containers/systemd/<hostname>.env` (`0600`), enables `ansible-pull.timer`, and triggers the initial pull immediately.
2. **Day 2 — GitHub changes ([`deploy/ansible/playbook.yml`](../deploy/ansible/playbook.yml))**: `ansible-pull.timer` periodically pulls from GitHub, syncs [`deploy/quadlets/`](../deploy/quadlets/) into `/etc/containers/systemd/`, and reloads/restarts the service whenever manifests change.
3. **Day 2 — Container image updates ([`deploy/quadlets/`](../deploy/quadlets/))**: `podman-auto-update.timer` automatically pulls newer registry digests (`AutoUpdate=registry`) and rolls back on failure.

```sh
# 1. Provide your Proxmox API token in ~/.tofu/.env (or export PROXMOX_VE_API_TOKEN)
# 2. First run copies terraform.tfvars.example -> deploy/tofu/proxmox/lxc/terraform.tfvars
mise run tofu-test proxmox/lxc

# 3. Tear down when done
mise run tofu-test-d proxmox/lxc
```

See [`docs/gitops.md`](gitops.md) for running both Helm and OpenTofu under Flux CD with External Secrets Operator.

---

## 4. Proxmox VE 9.1+ Native OCI-to-LXC (`deploy/tofu/proxmox/oci/`)

> [!WARNING]
> **Experimental / May Be Untested:** Native OCI-to-LXC is a newer Proxmox VE 9.1+ capability and is not guaranteed to work for all workloads.

Pulls a single OCI image directly via `proxmox_oci_image` and runs it as an unprivileged LXC without Ansible or Podman:

```sh
mise run tofu-test proxmox/oci
mise run tofu-test-d proxmox/oci
```

---

## Adding Alternative Deployment Methods

To add another deployment method (e.g., `deploy/tofu/gcp/cloud-run` or `deploy/tofu/aws/ecs`), create a dedicated directory under `deploy/`:

```text
deploy/
├── ansible/
├── helm/
├── quadlets/
├── tofu/
│   └── proxmox/
│       ├── fcos/
│       ├── lxc/
│       └── oci/
└── <new-method>/
```

Document its prerequisites and tasks in `mise.toml`, add any generated artifacts to `.gitignore`, and update this guide.
