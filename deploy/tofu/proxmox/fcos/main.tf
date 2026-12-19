locals {
  secrets_env_content = join("\n", [
    for k in sort(keys(var.app_secrets)) : "${k}=${var.app_secrets[k]}"
  ])

  has_git_deploy_key = var.git_deploy_key_file != null
  git_ssh_env_line   = local.has_git_deploy_key ? "Environment=\"GIT_SSH_COMMAND=ssh -i /root/.ssh/ansible_pull_deploy_key -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new\"\n" : ""

  has_sops_age_key = var.sops_age_key_file != null

  has_registry_auth = length(var.registry_auths) > 0
  registry_auth_json = local.has_registry_auth ? jsonencode({
    auths = {
      for server, creds in var.registry_auths : server => {
        auth = base64encode("${creds.username}:${creds.token}")
      }
    }
  }) : ""

  heartbeat_post_line = var.heartbeat_url != null ? "\nExecStartPost=/usr/bin/curl -fsS -m 10 \"${var.heartbeat_url}\"" : ""

  ignition_files = concat(
    [
      {
        path      = "/etc/hostname"
        mode      = 420 # 0644
        overwrite = true
        contents = {
          source = "data:text/plain;charset=utf-8;base64,${base64encode("${var.hostname}\n")}"
        }
      },
    ],
    length(var.app_secrets) > 0 ? [
      {
        path      = "/etc/containers/systemd/${var.hostname}.env"
        mode      = 384 # 0600
        overwrite = true
        contents = {
          source = "data:text/plain;charset=utf-8;base64,${base64encode("${local.secrets_env_content}\n")}"
        }
      },
    ] : [],
    local.has_git_deploy_key ? [
      {
        path      = "/root/.ssh/ansible_pull_deploy_key"
        mode      = 384 # 0600
        overwrite = true
        contents = {
          source = "data:text/plain;charset=utf-8;base64,${filebase64(var.git_deploy_key_file)}"
        }
      },
    ] : [],
    local.has_sops_age_key ? [
      {
        path      = "/etc/sops/age/keys.txt"
        mode      = 384 # 0600
        overwrite = true
        contents = {
          source = "data:text/plain;charset=utf-8;base64,${filebase64(var.sops_age_key_file)}"
        }
      },
    ] : [],
    local.has_registry_auth ? [
      {
        path      = "/etc/containers/auth.json"
        mode      = 384 # 0600
        overwrite = true
        contents = {
          source = "data:application/json;charset=utf-8;base64,${base64encode("${local.registry_auth_json}\n")}"
        }
      },
    ] : [],
  )

  ignition_config = jsonencode({
    ignition = {
      version = "3.4.0"
    }
    passwd = {
      users = [
        {
          name              = "core"
          sshAuthorizedKeys = var.ssh_public_keys
        },
      ]
    }
    storage = {
      files = local.ignition_files
    }
    systemd = {
      units = [
        {
          name     = "rpm-ostree-install-ansible.service"
          enabled  = true
          contents = <<-UNIT
            [Unit]
            Description=Install git-core and ansible-core via rpm-ostree on first boot
            Wants=network-online.target
            After=network-online.target
            ConditionPathExists=!/usr/bin/ansible-pull

            [Service]
            Type=oneshot
            RemainAfterExit=yes
            ExecStart=/bin/sh -c '/usr/bin/rpm-ostree install --idempotent --apply-live --allow-inactive git-core ansible-core || (/usr/bin/rpm-ostree install --idempotent --allow-inactive git-core ansible-core && /usr/bin/systemctl reboot)'
            ExecStartPost=/usr/bin/systemctl start --no-block ansible-pull.service

            [Install]
            WantedBy=multi-user.target
          UNIT
        },
        {
          name     = "ansible-pull.service"
          enabled  = false
          contents = <<-UNIT
            [Unit]
            Description=Pull and reconcile ${var.hostname} Quadlets from GitHub
            Wants=network-online.target
            After=network-online.target rpm-ostree-install-ansible.service
            ConditionPathExists=/usr/bin/ansible-pull

            [Service]
            Type=oneshot
            ${local.git_ssh_env_line}ExecStart=/usr/bin/ansible-pull -U ${var.git_repo_url} -C ${var.git_branch} -i localhost, -e service_name=${var.hostname} ${var.ansible_pull_playbook}${local.heartbeat_post_line}
          UNIT
        },
        {
          name     = "ansible-pull.timer"
          enabled  = true
          contents = <<-TIMER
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
        },
      ]
    }
  })
}

resource "proxmox_virtual_environment_file" "ignition" {
  content_type = "snippets"
  datastore_id = var.snippets_datastore_id
  node_name    = var.node_name

  source_raw {
    data      = local.ignition_config
    file_name = "${var.hostname}-ignition.json"
  }
}

resource "proxmox_virtual_environment_vm" "lab_service" {
  name        = var.hostname
  description = var.description
  node_name   = var.node_name
  vm_id       = var.vm_id
  tags        = var.tags
  on_boot     = var.on_boot

  clone {
    vm_id = var.template_vm_id
    full  = true
  }

  agent {
    enabled = true
  }

  cpu {
    cores = var.cpu_cores
    type  = var.cpu_type
  }

  memory {
    dedicated = var.memory_mb
  }

  disk {
    datastore_id = var.datastore_id
    interface    = "scsi0"
    size         = var.disk_size_gb
  }

  network_device {
    bridge  = var.network_bridge
    vlan_id = var.vlan_id
  }

  operating_system {
    type = "l26"
  }

  serial_device {}

  # Inject Ignition JSON via Proxmox snippets file (avoids QEMU CLI length limits and keeps secrets out of vm.conf)
  kvm_arguments = "-fw_cfg name=opt/com.coreos/config,file=${var.snippets_host_path}/${var.hostname}-ignition.json"

  depends_on = [proxmox_virtual_environment_file.ignition]
}
