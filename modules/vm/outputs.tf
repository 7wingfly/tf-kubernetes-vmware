output "vm_ip" {
  value = vsphere_virtual_machine.kubernetes_node.default_ip_address
}

output "vm_all_ips" {
  value = vsphere_virtual_machine.kubernetes_node.guest_ip_addresses
}

output "init_script" {
  value     = vsphere_virtual_machine.kubernetes_node.clone[0].customize[0].linux_options[0].script_text
  sensitive = true
}