output "vm_ip" {
  value = vsphere_virtual_machine.kubernetes_node.default_ip_address == null ? "Unknown" : vsphere_virtual_machine.kubernetes_node.default_ip_address
}

output "vm_all_ips" {
  value = vsphere_virtual_machine.kubernetes_node.guest_ip_addresses
}

output "init_script" {
  value = vsphere_virtual_machine.kubernetes_node.clone[0].customize[0].linux_options[0].script_text
}

output "k8s_join_command" {
  value     = var.k8s_master_node ? data.external.k8s_join_command[0].result.content : null
  sensitive = true
}

output "k8s_join_token" {
  value     = var.k8s_master_node ? try(regex("[a-z0-9]{6}\\.[a-z0-9]{16}", data.external.k8s_join_command[0].result.content), "Unknown") : null
  sensitive = true
}

output "k8s_join_cert_hash" {
  value     = var.k8s_master_node ? try(regex("sha256:.*$", data.external.k8s_join_command[0].result.content), "Unknown") : null
  sensitive = true
}

output "k8s_kube_config" {
  value     = var.k8s_master_node ? data.external.k8s_kube_config[0].result.content : null
  sensitive = true
}

output "k8s_installed_version" {
  value = var.k8s_master_node && var.k8s_version == "latest" ? data.external.k8s_installed_version[0].result.content : var.k8s_version
}
