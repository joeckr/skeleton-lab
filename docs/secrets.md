# Secrets & Private Registry Setup (SOPS + `age`, DHI/GHCR, Uptime Kuma)

For on-prem Proxmox LXC and Fedora CoreOS deployments without Kubernetes/ESO, this skeleton supports **encrypted Git-stored secrets using [SOPS](https://github.com/getsops/sops) + [`age`](https://github.com/FiloSottile/age)** alongside multi-registry auth (`dhi.io`, `ghcr.io`) and Uptime Kuma push heartbeats.

---

## 1. Git-Stored Encrypted Secrets (SOPS + `age`)

With SOPS + `age`, you commit an **encrypted** `deploy/quadlets/secrets.enc.env` file to your private Git repo. Only the host holding the matching `age` private key (`/etc/sops/age/keys.txt`, `0600`) can decrypt it during `ansible-pull`.

### One-Time Setup

1. **Generate an `age` keypair** (keep the private key file out of Git — store it in your password manager):
   ```sh
   mkdir -p ~/.config/sops/age
   age-keygen -o ~/.config/sops/age/lab-service.txt
   ```
   Copy the `public key: age1...` line printed by `age-keygen`.

2. **Put the `age` public key into [`.sops.yaml`](../.sops.yaml)** at the repo root:
   ```yaml
   creation_rules:
     - path_regex: deploy/quadlets/secrets\.enc\.env$
       age: >-
         age1<your-actual-public-key>
   ```

3. **Create and encrypt your secrets**:
   ```sh
   cp deploy/quadlets/secrets.env.example deploy/quadlets/secrets.env
   # Edit deploy/quadlets/secrets.env (gitignored) with real values

   mise run sops-encrypt
   rm deploy/quadlets/secrets.env   # optional once encrypted
   ```
   Commit `.sops.yaml` and `deploy/quadlets/secrets.enc.env` to Git. Plaintext values are never stored in Git.

4. **Provision the `age` private key on Day 1 via OpenTofu**:
   In `deploy/tofu/proxmox/lxc/terraform.tfvars` (or `proxmox/fcos/terraform.tfvars`):
   ```hcl
   sops_age_key_file = "/Users/you/.config/sops/age/lab-service.txt"
   ```
   OpenTofu writes the private key to `/etc/sops/age/keys.txt` (`0600`). On every `ansible-pull` run, [`deploy/ansible/playbook.yml`](../deploy/ansible/playbook.yml) automatically installs `sops`, decrypts `deploy/quadlets/secrets.enc.env` into `/etc/containers/systemd/<service_name>.env` (`0600`, `no_log: true`), wires the `10-secrets.conf` Quadlet drop-in, and restarts the service only if a secret changed.

### Rotating a Secret (Day 2)

```sh
export SOPS_AGE_KEY_FILE=~/.config/sops/age/lab-service.txt
mise run sops-edit
git commit -am "chore: rotate app secret" && git push
```
The LXC/FCOS host pulls the updated encrypted file on the next `ansible-pull.timer` tick and restarts the container automatically.

---

## 2. Private Registries (`dhi.io` & `ghcr.io`) and Private GitHub Repos

In `terraform.tfvars` for `proxmox/lxc` or `proxmox/fcos`:

```hcl
# Private GitHub repo (read-only SSH Deploy Key)
git_repo_url        = "git@github.com:joeckr/private-client-repo.git"
git_deploy_key_file = "/Users/you/.ssh/client_deploy_key"

# Multi-registry auth written to 0600 /etc/containers/auth.json
# Used automatically by Podman and podman-auto-update.timer
registry_auths = {
  "dhi.io"  = { username = "joeckr", token = "<docker-pat>" }
  "ghcr.io" = { username = "joeckr", token = "<ghcr-read-packages-pat>" }
}
```

---

## 3. Failure Alerting (Central Uptime Kuma Push Monitor)

Run a single central **Uptime Kuma** instance (e.g. from DHI in its own monitoring project) rather than bundling it inside each app deployment.

1. In Uptime Kuma, create a **Push** monitor (heartbeat interval = `20`–`30` minutes to match `ansible_pull_interval = "15m"`).
2. Set `heartbeat_url` in `terraform.tfvars`:
   ```hcl
   heartbeat_url = "https://status.example.com/api/push/<token>?status=up&msg=OK"
   ```
3. `ansible-pull.service` automatically pings that URL via `ExecStartPost=curl` after every successful reconciliation. If the host loses power, loses internet, or `ansible-pull` fails, Uptime Kuma alerts you automatically — with zero inbound ports needed on the client's network.
