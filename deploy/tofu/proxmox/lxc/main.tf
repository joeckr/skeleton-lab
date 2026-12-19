resource "proxmox_virtual_environment_container" "lab_service" {
  description   = var.description
  node_name     = var.node_name
  vm_id         = var.vm_id
  tags          = var.tags
  unprivileged  = var.unprivileged
  start_on_boot = var.start_on_boot

  features {
    nesting = true
  }

  cpu {
    cores = var.cpu_cores
  }

  memory {
    dedicated = var.memory_mb
    swap      = var.swap_mb
  }

  disk {
    datastore_id = var.datastore_id
    size         = var.disk_size_gb
  }

  operating_system {
    template_file_id = var.template_file_id
    type             = var.os_type
  }

  network_interface {
    name    = "eth0"
    bridge  = var.network_bridge
    vlan_id = var.vlan_id
  }

  initialization {
    hostname = var.hostname

    ip_config {
      ipv4 {
        address = var.ipv4_address
        gateway = var.ipv4_gateway
      }
    }

    user_account {
      keys = var.ssh_public_keys
    }
  }

  wait_for_ip {
    ipv4 = true
  }
}

locals {
  lxc_ipv4 = (
    var.ssh_host != null
    ? var.ssh_host
    : (
      var.ipv4_address != "dhcp"
      ? split("/", var.ipv4_address)[0]
      : try(proxmox_virtual_environment_container.lab_service.ipv4["eth0"], "")
    )
  )

  secrets_env_content = join("\n", [
    for k in sort(keys(var.app_secrets)) : "${k}=${var.app_secrets[k]}"
  ])
  secrets_env_b64 = base64encode(length(var.app_secrets) > 0 ? "${local.secrets_env_content}\n" : "")

  has_git_deploy_key = var.git_deploy_key_file != null
  git_deploy_key_b64 = local.has_git_deploy_key ? filebase64(var.git_deploy_key_file) : ""
  git_ssh_env_line   = local.has_git_deploy_key ? "Environment=\"GIT_SSH_COMMAND=ssh -i /root/.ssh/ansible_pull_deploy_key -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new\"\n" : ""

  has_sops_age_key = var.sops_age_key_file != null
  sops_age_key_b64 = local.has_sops_age_key ? filebase64(var.sops_age_key_file) : ""

  has_registry_auth = length(var.registry_auths) > 0
  registry_auth_b64 = local.has_registry_auth ? base64encode(jsonencode({
    auths = {
      for server, creds in var.registry_auths : server => {
        auth = base64encode("${creds.username}:${creds.token}")
      }
    }
  })) : ""

  heartbeat_post_line = var.heartbeat_url != null ? "\nExecStartPost=/usr/bin/curl -fsS -m 10 \"${var.heartbeat_url}\"" : ""
}

resource "terraform_data" "ansible_pull_bootstrap" {
  count = var.enable_ansible_pull ? 1 : 0

  triggers_replace = {
    container_id          = proxmox_virtual_environment_container.lab_service.id
    hostname              = var.hostname
    git_repo_url          = var.git_repo_url
    git_branch            = var.git_branch
    ansible_pull_playbook = var.ansible_pull_playbook
    ansible_pull_interval = var.ansible_pull_interval
    app_secrets_hash      = sha256(jsonencode(var.app_secrets))
    git_deploy_key_hash   = local.has_git_deploy_key ? sha256(local.git_deploy_key_b64) : ""
    sops_age_key_hash     = local.has_sops_age_key ? sha256(local.sops_age_key_b64) : ""
    registry_auth_hash    = local.has_registry_auth ? sha256(local.registry_auth_b64) : ""
    heartbeat_url_hash    = var.heartbeat_url != null ? sha256(var.heartbeat_url) : ""
  }

  connection {
    type        = "ssh"
    host        = local.lxc_ipv4
    user        = var.ssh_user
    private_key = var.ssh_private_key_file != null ? file(var.ssh_private_key_file) : null
  }

  provisioner "remote-exec" {
    inline = [
      "set -euo pipefail",
      "export DEBIAN_FRONTEND=noninteractive",
      "apt-get update",
      "apt-get install -y --no-install-recommends git ansible ca-certificates curl",
      "mkdir -p /etc/containers/systemd /root/.ssh /etc/sops/age && chmod 0700 /root/.ssh /etc/sops/age",
      length(var.app_secrets) > 0
      ? "printf '%s' '${local.secrets_env_b64}' | base64 -d > /etc/containers/systemd/${var.hostname}.env && chmod 0600 /etc/containers/systemd/${var.hostname}.env"
      : "true",
      local.has_git_deploy_key
      ? "printf '%s' '${local.git_deploy_key_b64}' | base64 -d > /root/.ssh/ansible_pull_deploy_key && chmod 0600 /root/.ssh/ansible_pull_deploy_key"
      : "rm -f /root/.ssh/ansible_pull_deploy_key",
      local.has_sops_age_key
      ? "printf '%s' '${local.sops_age_key_b64}' | base64 -d > /etc/sops/age/keys.txt && chmod 0600 /etc/sops/age/keys.txt"
      : "rm -f /etc/sops/age/keys.txt",
      local.has_registry_auth
      ? "printf '%s' '${local.registry_auth_b64}' | base64 -d > /etc/containers/auth.json && chmod 0600 /etc/containers/auth.json"
      : "rm -f /etc/containers/auth.json",
      <<-EOT
      cat <<'UNIT' > /etc/systemd/system/ansible-pull.service
      [Unit]
      Description=Pull and reconcile ${var.hostname} Quadlets from GitHub
      After=network-online.target
      Wants=network-online.target

      [Service]
      Type=oneshot
      ${local.git_ssh_env_line}ExecStart=/usr/bin/ansible-pull -U ${var.git_repo_url} -C ${var.git_branch} -i localhost, -e service_name=${var.hostname} ${var.ansible_pull_playbook}${local.heartbeat_post_line}
      UNIT
      EOT
      ,
      <<-EOT
      cat <<'TIMER' > /etc/systemd/system/ansible-pull.timer
      [Unit]
      Description=Periodic ansible-pull reconciliation for ${var.hostname}

      [Timer]
      OnBootSec=2m
      OnUnitActiveSec=${var.ansible_pull_interval}
      RandomizedDelaySec=60s
      Persistent=true

      [Install]
      WantedBy=timers.target
      TIMER
      EOT
      ,
      "systemctl daemon-reload",
      "systemctl enable --now ansible-pull.timer",
      "systemctl start ansible-pull.service",
    ]
  }

  depends_on = [proxmox_virtual_environment_container.lab_service]
}
