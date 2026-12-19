# Podman Quadlets (`deploy/quadlets/`)

Native, declarative [Podman Quadlet](https://docs.podman.io/en/latest/markdown/podman-systemd.unit.5.html) systemd units for running the service on any Linux host or Proxmox LXC with Podman 4.4+ (e.g., Debian 13+ or Ubuntu 24.04+).

## Files

- `lab-service.volume` — Managed Podman volume (`lab-data`).
- `lab-service.container` — Hardened container unit (`ReadOnly=true`, `DropCapability=ALL`, `NoNewPrivileges=true`, healthcheck, and `AutoUpdate=registry`).

## How It Stays Up to Date

1. **Manifest / config changes in GitHub**: Reconciled automatically by `ansible-pull` running on a systemd timer inside the LXC (see [`deploy/ansible/`](../ansible/)).
2. **Container image updates**: Reconciled automatically by `podman-auto-update.timer` (`AutoUpdate=registry`), with automatic rollback if the new container fails to start or fails its healthcheck.

## Manual Standalone Usage

```sh
sudo cp deploy/quadlets/lab-service.volume deploy/quadlets/lab-service.container /etc/containers/systemd/
sudo systemctl daemon-reload
sudo systemctl start lab-service
sudo systemctl enable --now podman-auto-update.timer
```
