variable "proxmox_endpoint" {
  description = "Proxmox VE API endpoint URL (e.g. https://pve.example.com:8006/)"
  type        = string
}

variable "proxmox_api_token" {
  description = "Proxmox VE API token (user@realm!token-id=secret; root@pam required for kvm_arguments). Leave null to use PROXMOX_VE_API_TOKEN env var."
  type        = string
  default     = null
  sensitive   = true
}

variable "proxmox_insecure" {
  description = "Skip TLS certificate verification when connecting to Proxmox VE"
  type        = bool
  default     = false
}

variable "node_name" {
  description = "Target Proxmox VE node name"
  type        = string
}

variable "vm_id" {
  description = "Optional explicit VM ID (null lets Proxmox assign the next available ID)"
  type        = number
  default     = null
}

variable "template_vm_id" {
  description = "Source Fedora CoreOS (qemu variant) VM template ID to clone on Proxmox VE"
  type        = number
}

variable "hostname" {
  description = "Name and hostname for the Fedora CoreOS VM (also passed to ansible-pull as service_name)"
  type        = string
  default     = "lab-service"
}

variable "description" {
  description = "VM description shown in Proxmox VE"
  type        = string
  default     = "Lab service Fedora CoreOS VM managed by OpenTofu, Ignition, and ansible-pull"
}

variable "tags" {
  description = "Tags applied to the VM in Proxmox VE"
  type        = list(string)
  default     = ["lab", "tofu", "fcos"]
}

variable "on_boot" {
  description = "Start the VM automatically when the Proxmox node boots"
  type        = bool
  default     = false
}

variable "cpu_cores" {
  description = "Number of CPU cores allocated to the VM"
  type        = number
  default     = 2
}

variable "cpu_type" {
  description = "QEMU CPU type (e.g. x86-64-v2-AES or host)"
  type        = string
  default     = "x86-64-v2-AES"
}

variable "memory_mb" {
  description = "Dedicated memory in MiB"
  type        = number
  default     = 2048
}

variable "datastore_id" {
  description = "Proxmox datastore ID for the VM disk"
  type        = string
  default     = "local-lvm"
}

variable "snippets_datastore_id" {
  description = "Proxmox datastore ID with Snippets content enabled for storing the Ignition JSON file"
  type        = string
  default     = "local"
}

variable "snippets_host_path" {
  description = "Filesystem path on the Proxmox host where the snippets datastore stores snippet files"
  type        = string
  default     = "/var/lib/vz/snippets"
}

variable "disk_size_gb" {
  description = "Primary disk size in GiB"
  type        = number
  default     = 20
}

variable "network_bridge" {
  description = "Proxmox network bridge for the VM NIC"
  type        = string
  default     = "vmbr0"
}

variable "vlan_id" {
  description = "Optional VLAN tag for the VM NIC"
  type        = number
  default     = null
}

variable "ssh_public_keys" {
  description = "List of SSH public keys injected into the Fedora CoreOS 'core' user via Ignition"
  type        = list(string)
  default     = []
}

variable "git_repo_url" {
  description = "Git repository URL pulled by ansible-pull inside the Fedora CoreOS VM"
  type        = string
  default     = "https://github.com/joeckr/skeleton-lab.git"
}

variable "git_branch" {
  description = "Git branch or ref tracked by ansible-pull"
  type        = string
  default     = "main"
}

variable "ansible_pull_playbook" {
  description = "Path to the Ansible playbook relative to the Git repository root"
  type        = string
  default     = "deploy/ansible/playbook.yml"
}

variable "ansible_pull_interval" {
  description = "Systemd OnUnitActiveSec interval for recurring ansible-pull runs (e.g. 15m, 1h)"
  type        = string
  default     = "15m"
}

variable "app_secrets" {
  description = "Sensitive key/value pairs written via Ignition to a 0600 EnvironmentFile for Quadlets (e.g. from ESO via Flux varsFrom)"
  type        = map(string)
  default     = {}
  sensitive   = true
}

variable "git_deploy_key_file" {
  description = "Optional path to a read-only SSH deploy key for pulling private GitHub repos via ansible-pull"
  type        = string
  default     = null
}

variable "sops_age_key_file" {
  description = "Optional path to a SOPS age private key file written via Ignition to /etc/sops/age/keys.txt (0600)"
  type        = string
  default     = null
}

variable "registry_auths" {
  description = "Map of container registry hostnames (e.g. dhi.io, ghcr.io) to username/token credentials written to 0600 /etc/containers/auth.json"
  type = map(object({
    username = string
    token    = string
  }))
  default   = {}
  sensitive = true
}

variable "heartbeat_url" {
  description = "Optional push monitor URL (e.g. Uptime Kuma or Gatus) pinged via curl after each successful ansible-pull run"
  type        = string
  default     = null
  sensitive   = true
}
