# Proxmox LXC (OpenTofu + `ansible-pull` + Podman Quadlets)

OpenTofu configuration for provisioning an unprivileged Proxmox VE LXC container using the [`bpg/proxmox`](https://registry.terraform.io/providers/bpg/proxmox/latest/docs) provider and bootstrapping **`ansible-pull`** on a recurring systemd timer inside the LXC.

- **Day 1 (OpenTofu)**: Provisions the Debian 13+ LXC, installs `git` and `ansible`, writes optional `app_secrets` to `/etc/containers/systemd/<hostname>.env` (`0600`), enables `ansible-pull.timer`, and triggers the initial pull immediately.
- **Day 2 — GitHub changes (`ansible-pull`)**: Periodically pulls [`deploy/ansible/playbook.yml`](../../../ansible/playbook.yml) and [`deploy/quadlets/`](../../../quadlets/) directly from GitHub, syncing any manifest updates and reloading systemd automatically (no inbound SSH or custom Flux runner required).
- **Day 2 — Image updates (Podman Quadlets)**: `podman-auto-update.timer` automatically pulls newer registry digests (`AutoUpdate=registry`) and rolls back on failure.

## Prerequisites

- [OpenTofu](https://opentofu.org/) (`mise install` installs `opentofu` automatically)
- A Proxmox VE host with an API token and a Debian 13+ (or Ubuntu 24.04+) LXC template for Podman 4.4+ Quadlet support

## Quick Start (Local)

1. Copy the example variables file and fill in your environment values:
   ```sh
   cp deploy/tofu/proxmox/lxc/terraform.tfvars.example deploy/tofu/proxmox/lxc/terraform.tfvars
   ```
2. Provide your Proxmox VE API token in `~/.tofu/.env` (or export `PROXMOX_VE_API_TOKEN`).
3. Run the one-command test helper (uses `~/.ssh/proxmox_lab` automatically):
   ```sh
   mise run tofu-test proxmox/lxc
   ```
4. Tear down when finished:
   ```sh
   mise run tofu-test-d proxmox/lxc
   ```

## GitOps (Flux CD `tofu-controller` + External Secrets)

See [`docs/gitops.md`](../../../../docs/gitops.md) for complete Flux `Terraform` CR, `HelmRelease`, and `ExternalSecret` examples.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.6.0 |
| <a name="requirement_proxmox"></a> [proxmox](#requirement\_proxmox) | ~> 0.78 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_proxmox"></a> [proxmox](#provider\_proxmox) | 0.125.0 |
| <a name="provider_terraform"></a> [terraform](#provider\_terraform) | n/a |

## Modules

No modules.

## Resources

| Name | Type |
|------|------|
| [proxmox_virtual_environment_container.lab_service](https://registry.terraform.io/providers/bpg/proxmox/latest/docs/resources/virtual_environment_container) | resource |
| [terraform_data.ansible_pull_bootstrap](https://registry.terraform.io/providers/hashicorp/terraform/latest/docs/resources/data) | resource |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_ansible_pull_interval"></a> [ansible\_pull\_interval](#input\_ansible\_pull\_interval) | Systemd OnUnitActiveSec interval for recurring ansible-pull runs (e.g. 15m, 1h) | `string` | `"15m"` | no |
| <a name="input_ansible_pull_playbook"></a> [ansible\_pull\_playbook](#input\_ansible\_pull\_playbook) | Path to the Ansible playbook relative to the Git repository root | `string` | `"deploy/ansible/playbook.yml"` | no |
| <a name="input_app_secrets"></a> [app\_secrets](#input\_app\_secrets) | Sensitive key/value pairs written to a 0600 EnvironmentFile on the LXC for Quadlets (e.g. from ESO via Flux varsFrom) | `map(string)` | `{}` | no |
| <a name="input_cpu_cores"></a> [cpu\_cores](#input\_cpu\_cores) | Number of CPU cores allocated to the container | `number` | `1` | no |
| <a name="input_datastore_id"></a> [datastore\_id](#input\_datastore\_id) | Proxmox datastore ID for the container root disk | `string` | `"local-lvm"` | no |
| <a name="input_description"></a> [description](#input\_description) | Container description shown in Proxmox VE | `string` | `"Lab service LXC container managed by OpenTofu and ansible-pull"` | no |
| <a name="input_disk_size_gb"></a> [disk\_size\_gb](#input\_disk\_size\_gb) | Root filesystem size in GiB | `number` | `8` | no |
| <a name="input_enable_ansible_pull"></a> [enable\_ansible\_pull](#input\_enable\_ansible\_pull) | Bootstrap git, ansible, and a recurring ansible-pull systemd timer inside the LXC on Day 1 | `bool` | `true` | no |
| <a name="input_git_branch"></a> [git\_branch](#input\_git\_branch) | Git branch or ref tracked by ansible-pull | `string` | `"main"` | no |
| <a name="input_git_deploy_key_file"></a> [git\_deploy\_key\_file](#input\_git\_deploy\_key\_file) | Optional path to a read-only SSH deploy key for pulling private GitHub repos via ansible-pull | `string` | `null` | no |
| <a name="input_git_repo_url"></a> [git\_repo\_url](#input\_git\_repo\_url) | Git repository URL pulled by ansible-pull inside the LXC | `string` | `"https://github.com/joeckr/skeleton-lab.git"` | no |
| <a name="input_heartbeat_url"></a> [heartbeat\_url](#input\_heartbeat\_url) | Optional push monitor URL (e.g. Uptime Kuma or Gatus) pinged via curl after each successful ansible-pull run | `string` | `null` | no |
| <a name="input_hostname"></a> [hostname](#input\_hostname) | Hostname for the LXC container (also passed to ansible-pull as service\_name) | `string` | `"lab-service"` | no |
| <a name="input_ipv4_address"></a> [ipv4\_address](#input\_ipv4\_address) | IPv4 CIDR address (e.g. 192.168.1.50/24) or 'dhcp' | `string` | `"dhcp"` | no |
| <a name="input_ipv4_gateway"></a> [ipv4\_gateway](#input\_ipv4\_gateway) | IPv4 gateway address (leave null when using DHCP) | `string` | `null` | no |
| <a name="input_memory_mb"></a> [memory\_mb](#input\_memory\_mb) | Dedicated memory in MiB | `number` | `512` | no |
| <a name="input_network_bridge"></a> [network\_bridge](#input\_network\_bridge) | Proxmox network bridge for eth0 | `string` | `"vmbr0"` | no |
| <a name="input_node_name"></a> [node\_name](#input\_node\_name) | Target Proxmox VE node name | `string` | n/a | yes |
| <a name="input_os_type"></a> [os\_type](#input\_os\_type) | Container OS type (e.g. debian, ubuntu, alpine) | `string` | `"debian"` | no |
| <a name="input_proxmox_api_token"></a> [proxmox\_api\_token](#input\_proxmox\_api\_token) | Proxmox VE API token (user@realm!token-id=secret). Leave null to use PROXMOX\_VE\_API\_TOKEN env var. | `string` | `null` | no |
| <a name="input_proxmox_endpoint"></a> [proxmox\_endpoint](#input\_proxmox\_endpoint) | Proxmox VE API endpoint URL (e.g. https://pve.example.com:8006/) | `string` | n/a | yes |
| <a name="input_proxmox_insecure"></a> [proxmox\_insecure](#input\_proxmox\_insecure) | Skip TLS certificate verification when connecting to Proxmox VE | `bool` | `false` | no |
| <a name="input_registry_auths"></a> [registry\_auths](#input\_registry\_auths) | Map of container registry hostnames (e.g. dhi.io, ghcr.io) to username/token credentials written to 0600 /etc/containers/auth.json | <pre>map(object({<br/>    username = string<br/>    token    = string<br/>  }))</pre> | `{}` | no |
| <a name="input_sops_age_key_file"></a> [sops\_age\_key\_file](#input\_sops\_age\_key\_file) | Optional path to a SOPS age private key file written to /etc/sops/age/keys.txt (0600) for decrypting Git-stored secrets | `string` | `null` | no |
| <a name="input_ssh_host"></a> [ssh\_host](#input\_ssh\_host) | Optional override for SSH bootstrap IP/hostname (defaults to the LXC eth0 IPv4 address) | `string` | `null` | no |
| <a name="input_ssh_private_key_file"></a> [ssh\_private\_key\_file](#input\_ssh\_private\_key\_file) | Path to the SSH private key used for Day-1 bootstrap (e.g. ~/.ssh/proxmox\_lab or mounted Secret in Flux) | `string` | `null` | no |
| <a name="input_ssh_public_keys"></a> [ssh\_public\_keys](#input\_ssh\_public\_keys) | List of SSH public keys injected into the container root user | `list(string)` | `[]` | no |
| <a name="input_ssh_user"></a> [ssh\_user](#input\_ssh\_user) | SSH user for Day-1 ansible-pull bootstrap inside the LXC | `string` | `"root"` | no |
| <a name="input_start_on_boot"></a> [start\_on\_boot](#input\_start\_on\_boot) | Start the container automatically when the Proxmox node boots | `bool` | `false` | no |
| <a name="input_swap_mb"></a> [swap\_mb](#input\_swap\_mb) | Swap memory in MiB | `number` | `512` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags applied to the LXC container in Proxmox VE | `list(string)` | <pre>[<br/>  "lab",<br/>  "tofu"<br/>]</pre> | no |
| <a name="input_template_file_id"></a> [template\_file\_id](#input\_template\_file\_id) | Proxmox container template ID (requires Podman 4.4+ for Quadlets, e.g. Debian 13+: local:vztmpl/debian-13-standard\_13.1-2\_amd64.tar.zst) | `string` | n/a | yes |
| <a name="input_unprivileged"></a> [unprivileged](#input\_unprivileged) | Run the LXC container as unprivileged (recommended) | `bool` | `true` | no |
| <a name="input_vlan_id"></a> [vlan\_id](#input\_vlan\_id) | Optional VLAN tag for eth0 | `number` | `null` | no |
| <a name="input_vm_id"></a> [vm\_id](#input\_vm\_id) | Optional explicit LXC container ID (null lets Proxmox assign the next available ID) | `number` | `null` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_container_id"></a> [container\_id](#output\_container\_id) | Proxmox VE VMID of the provisioned LXC container |
| <a name="output_hostname"></a> [hostname](#output\_hostname) | Configured hostname of the LXC container |
| <a name="output_ipv4_addresses"></a> [ipv4\_addresses](#output\_ipv4\_addresses) | IPv4 addresses reported by the container network interfaces |
| <a name="output_node_name"></a> [node\_name](#output\_node\_name) | Proxmox VE node hosting the LXC container |
<!-- END_TF_DOCS -->
