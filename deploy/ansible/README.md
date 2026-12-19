# Ansible Pull (`deploy/ansible/`)

Pull-based Ansible playbook executed **inside the target LXC / Linux host** via `ansible-pull` on a systemd timer (bootstrapped on Day 1 by [`deploy/tofu/proxmox/lxc/`](../tofu/proxmox/lxc/)).

## What It Does

1. Installs `podman` if not already present.
2. Syncs the native Quadlet manifests from [`deploy/quadlets/`](../quadlets/) into `/etc/containers/systemd/`.
3. Wires a Quadlet drop-in (`10-secrets.conf`) if a `0600` `/etc/containers/systemd/lab-service.env` secrets file was provisioned on the host.
4. Reloads systemd and restarts `lab-service` only when Quadlet files change.
5. Enables `podman-auto-update.timer` so container image updates roll out automatically from the registry.

## Manual Execution on a Host

```sh
ansible-pull \
  -U https://github.com/joeckr/skeleton-lab.git \
  -C main \
  -i localhost, \
  deploy/ansible/playbook.yml
```
