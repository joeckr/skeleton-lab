output "vm_id" {
  description = "Proxmox VE VMID of the provisioned Fedora CoreOS VM"
  value       = proxmox_virtual_environment_vm.lab_service.id
}

output "hostname" {
  description = "Configured hostname of the Fedora CoreOS VM"
  value       = var.hostname
}

output "node_name" {
  description = "Proxmox VE node hosting the Fedora CoreOS VM"
  value       = proxmox_virtual_environment_vm.lab_service.node_name
}

output "ipv4_addresses" {
  description = "IPv4 addresses reported by the QEMU Guest Agent"
  value       = proxmox_virtual_environment_vm.lab_service.ipv4_addresses
}
