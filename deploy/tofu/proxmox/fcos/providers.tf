# Authenticate via var.proxmox_api_token (e.g. Flux tofu-controller varsFrom)
# or via environment variable (PROXMOX_VE_API_TOKEN="user@pam!token-id=token-secret").
# Note: Proxmox VE requires root@pam permissions to pass QEMU kvm_arguments (-fw_cfg for Ignition).
# See https://registry.terraform.io/providers/bpg/proxmox/latest/docs
provider "proxmox" {
  endpoint  = var.proxmox_endpoint
  api_token = var.proxmox_api_token
  insecure  = var.proxmox_insecure
}
