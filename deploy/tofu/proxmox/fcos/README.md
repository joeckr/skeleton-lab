# Proxmox Fedora CoreOS (OpenTofu + Ignition + `ansible-pull` + Podman Quadlets)

OpenTofu configuration for provisioning a **Fedora CoreOS (FCOS)** VM on Proxmox VE using the [`bpg/proxmox`](https://registry.terraform.io/providers/bpg/proxmox/latest/docs) provider, injecting an **Ignition v3.4.0** configuration natively via QEMU `-fw_cfg` (`kvm_arguments`) with zero SSH provisioners required on Day 1.

- **Day 1 (OpenTofu + Ignition)**: Clones an FCOS (`qemu` variant) VM template and injects Ignition to configure the `core` SSH keys, `/etc/hostname`, optional `0600` `/etc/containers/systemd/<hostname>.env` secrets, a first-boot `rpm-ostree-install-ansible.service` (`git-core` + `ansible-core`), and `ansible-pull.timer`.
- **Day 2 — GitHub changes (`ansible-pull`)**: Periodically pulls [`deploy/ansible/playbook.yml`](../../../ansible/playbook.yml) and [`deploy/quadlets/`](../../../quadlets/) directly from GitHub, syncing Quadlet units into `/etc/containers/systemd/` and reloading systemd automatically (Podman is already built into FCOS).
- **Day 2 — Image updates (Podman Quadlets)**: `podman-auto-update.timer` automatically pulls newer registry digests (`AutoUpdate=registry`) and rolls back on failure.

## Prerequisites

- [OpenTofu](https://opentofu.org/) (`mise install` installs `opentofu` automatically)
- A Proxmox VE host with a `root@pam` API token (required by Proxmox VE for `kvm_arguments` / `-fw_cfg`) and **Snippets** enabled on the `local` datastore (**Datacenter → Storage → `local` → Edit → Content → Snippets**)
- A Fedora CoreOS (`qemu` qcow2) VM template on your Proxmox node (e.g., VMID `9000`)

## Quick Start (Local)

1. Provide your Proxmox VE API token in `~/.tofu/.env` (or export `PROXMOX_VE_API_TOKEN`).
2. Run the one-command test helper (creates `terraform.tfvars` on first run, uses `~/.ssh/proxmox_lab` automatically):
   ```sh
   mise run tofu-test proxmox/fcos
   ```
3. Tear down when finished:
   ```sh
   mise run tofu-test-d proxmox/fcos
   ```

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.6.0 |
| <a name="requirement_proxmox"></a> [proxmox](#requirement\_proxmox) | ~> 0.78 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_proxmox"></a> [proxmox](#provider\_proxmox) | ~> 0.78 |

## Modules

No modules.

## Resources

| Name | Type |
|------|------|
| [proxmox_virtual_environment_file.ignition](https://registry.terraform.io/providers/bpg/proxmox/latest/docs/resources/virtual_environment_file) | resource |
| [proxmox_virtual_environment_vm.lab_service](https://registry.terraform.io/providers/bpg/proxmox/latest/docs/resources/virtual_environment_vm) | resource |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_ansible_pull_interval"></a> [ansible\_pull\_interval](#input\_ansible\_pull\_interval) | Systemd OnUnitActiveSec interval for recurring ansible-pull runs (e.g. 15m, 1h) | `string` | `"15m"` | no |
| <a name="input_ansible_pull_playbook"></a> [ansible\_pull\_playbook](#input\_ansible\_pull\_playbook) | Path to the Ansible playbook relative to the Git repository root | `string` | `"deploy/ansible/playbook.yml"` | no |
| <a name="input_app_secrets"></a> [app\_secrets](#input\_app\_secrets) | Sensitive key/value pairs written via Ignition to a 0600 EnvironmentFile for Quadlets (e.g. from ESO via Flux varsFrom) | `map(string)` | `{}` | no |
| <a name="input_cpu_cores"></a> [cpu\_cores](#input\_cpu\_cores) | Number of CPU cores allocated to the VM | `number` | `2` | no |
| <a name="input_cpu_type"></a> [cpu\_type](#input\_cpu\_type) | QEMU CPU type (e.g. x86-64-v2-AES or host) | `string` | `"x86-64-v2-AES"` | no |
| <a name="input_datastore_id"></a> [datastore\_id](#input\_datastore\_id) | Proxmox datastore ID for the VM disk | `string` | `"local-lvm"` | no |
| <a name="input_description"></a> [description](#input\_description) | VM description shown in Proxmox VE | `string` | `"Lab service Fedora CoreOS VM managed by OpenTofu, Ignition, and ansible-pull"` | no |
| <a name="input_disk_size_gb"></a> [disk\_size\_gb](#input\_disk\_size\_gb) | Primary disk size in GiB | `number` | `20` | no |
| <a name="input_git_branch"></a> [git\_branch](#input\_git\_branch) | Git branch or ref tracked by ansible-pull | `string` | `"main"` | no |
| <a name="input_git_deploy_key_file"></a> [git\_deploy\_key\_file](#input\_git\_deploy\_key\_file) | Optional path to a read-only SSH deploy key for pulling private GitHub repos via ansible-pull | `string` | `null` | no |
| <a name="input_git_repo_url"></a> [git\_repo\_url](#input\_git\_repo\_url) | Git repository URL pulled by ansible-pull inside the Fedora CoreOS VM | `string` | `"https://github.com/joeckr/skeleton-lab.git"` | no |
| <a name="input_heartbeat_url"></a> [heartbeat\_url](#input\_heartbeat\_url) | Optional push monitor URL (e.g. Uptime Kuma or Gatus) pinged via curl after each successful ansible-pull run | `string` | `null` | no |
| <a name="input_hostname"></a> [hostname](#input\_hostname) | Name and hostname for the Fedora CoreOS VM (also passed to ansible-pull as service\_name) | `string` | `"lab-service"` | no |
| <a name="input_memory_mb"></a> [memory\_mb](#input\_memory\_mb) | Dedicated memory in MiB | `number` | `2048` | no |
| <a name="input_network_bridge"></a> [network\_bridge](#input\_network\_bridge) | Proxmox network bridge for the VM NIC | `string` | `"vmbr0"` | no |
| <a name="input_node_name"></a> [node\_name](#input\_node\_name) | Target Proxmox VE node name | `string` | n/a | yes |
| <a name="input_on_boot"></a> [on\_boot](#input\_on\_boot) | Start the VM automatically when the Proxmox node boots | `bool` | `false` | no |
| <a name="input_proxmox_api_token"></a> [proxmox\_api\_token](#input\_proxmox\_api\_token) | Proxmox VE API token (user@realm!token-id=secret; root@pam required for kvm\_arguments). Leave null to use PROXMOX\_VE\_API\_TOKEN env var. | `string` | `null` | no |
| <a name="input_proxmox_endpoint"></a> [proxmox\_endpoint](#input\_proxmox\_endpoint) | Proxmox VE API endpoint URL (e.g. https://pve.example.com:8006/) | `string` | n/a | yes |
| <a name="input_proxmox_insecure"></a> [proxmox\_insecure](#input\_proxmox\_insecure) | Skip TLS certificate verification when connecting to Proxmox VE | `bool` | `false` | no |
| <a name="input_registry_auths"></a> [registry\_auths](#input\_registry\_auths) | Map of container registry hostnames (e.g. dhi.io, ghcr.io) to username/token credentials written to 0600 /etc/containers/auth.json | <pre>map(object({<br/>    username = string<br/>    token    = string<br/>  }))</pre> | `{}` | no |
| <a name="input_snippets_datastore_id"></a> [snippets\_datastore\_id](#input\_snippets\_datastore\_id) | Proxmox datastore ID with Snippets content enabled for storing the Ignition JSON file | `string` | `"local"` | no |
| <a name="input_snippets_host_path"></a> [snippets\_host\_path](#input\_snippets\_host\_path) | Filesystem path on the Proxmox host where the snippets datastore stores snippet files | `string` | `"/var/lib/vz/snippets"` | no |
| <a name="input_sops_age_key_file"></a> [sops\_age\_key\_file](#input\_sops\_age\_key\_file) | Optional path to a SOPS age private key file written via Ignition to /etc/sops/age/keys.txt (0600) | `string` | `null` | no |
| <a name="input_ssh_public_keys"></a> [ssh\_public\_keys](#input\_ssh\_public\_keys) | List of SSH public keys injected into the Fedora CoreOS 'core' user via Ignition | `list(string)` | `[]` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags applied to the VM in Proxmox VE | `list(string)` | <pre>[<br/>  "lab",<br/>  "tofu",<br/>  "fcos"<br/>]</pre> | no |
| <a name="input_template_vm_id"></a> [template\_vm\_id](#input\_template\_vm\_id) | Source Fedora CoreOS (qemu variant) VM template ID to clone on Proxmox VE | `number` | n/a | yes |
| <a name="input_vlan_id"></a> [vlan\_id](#input\_vlan\_id) | Optional VLAN tag for the VM NIC | `number` | `null` | no |
| <a name="input_vm_id"></a> [vm\_id](#input\_vm\_id) | Optional explicit VM ID (null lets Proxmox assign the next available ID) | `number` | `null` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_hostname"></a> [hostname](#output\_hostname) | Configured hostname of the Fedora CoreOS VM |
| <a name="output_ipv4_addresses"></a> [ipv4\_addresses](#output\_ipv4\_addresses) | IPv4 addresses reported by the QEMU Guest Agent |
| <a name="output_node_name"></a> [node\_name](#output\_node\_name) | Proxmox VE node hosting the Fedora CoreOS VM |
| <a name="output_vm_id"></a> [vm\_id](#output\_vm\_id) | Proxmox VE VMID of the provisioned Fedora CoreOS VM |
<!-- END_TF_DOCS -->
