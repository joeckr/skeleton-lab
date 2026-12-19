# Documentation

Detailed documentation for this lab service skeleton lives in this directory, keeping the root [`README.md`](../README.md) focused on a high-level overview and quick start.

## Contents

- [Deployment Methods](deployment.md) — Local Compose, Kubernetes (Helm), Proxmox VE LXC (OpenTofu + Ansible rendering Helm to Quadlet `.kube`), and extending `deploy/` with additional targets.
- [GitOps (Flux CD & External Secrets)](gitops.md) — Reconciling Helm and Proxmox LXC (`tofu-controller` + `ansible-pull`) with Flux CD and ESO secret injection.
- [Secrets, Private Registries & Alerting](secrets.md) — SOPS + `age` encrypted Git secrets, `dhi.io`/`ghcr.io` auth, private GitHub deploy keys, and Uptime Kuma push heartbeats.
- [Security & Hardened Architecture](security.md) — Kubernetes Pod Security Standards (`restricted`), compliance matrix, hardened Podman setup, and unprivileged LXC defaults.
- [Testing & Validation](testing.md) — End-to-end validation workflow across Compose, Podman Play Kube, live Kubernetes clusters, and OpenTofu.
