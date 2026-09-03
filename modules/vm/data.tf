data "external" "k8s_join_command" {
  count   = var.k8s_master_node ? 1 : 0
  program = ["pwsh", "${local.scripts_path}/Get-KubeJoinCommand.ps1"]
  query = {
    power_state = vsphere_virtual_machine.kubernetes_node.power_state
    ip_address  = var.primary_ip_address != null ? var.primary_ip_address : vsphere_virtual_machine.kubernetes_node.default_ip_address
    username    = var.ssh_username
    keyfile     = var.ssh_key_file
  }
  depends_on = [vsphere_virtual_machine.kubernetes_node]
}

data "external" "k8s_kube_config" {
  count   = var.k8s_master_node ? 1 : 0
  program = ["pwsh", "${local.scripts_path}/Get-KubeConfig.ps1"]
  query = {
    power_state = vsphere_virtual_machine.kubernetes_node.power_state
    ip_address  = var.primary_ip_address != null ? var.primary_ip_address : vsphere_virtual_machine.kubernetes_node.default_ip_address
    username    = var.ssh_username
    keyfile     = var.ssh_key_file
  }
  depends_on = [vsphere_virtual_machine.kubernetes_node]
}

data "external" "k8s_installed_version" {
  count   = var.k8s_master_node ? 1 : 0
  program = ["pwsh", "${local.scripts_path}/Get-KubeVersion.ps1"]
  query = {
    power_state = vsphere_virtual_machine.kubernetes_node.power_state
    ip_address  = var.primary_ip_address != null ? var.primary_ip_address : vsphere_virtual_machine.kubernetes_node.default_ip_address
    username    = var.ssh_username
    keyfile     = var.ssh_key_file
  }
  depends_on = [vsphere_virtual_machine.kubernetes_node]
}
