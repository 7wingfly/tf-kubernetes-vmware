data "external" "k8s_join_command" {
  count   = var.k8s_master_node ? 1 : 0
  program = ["pwsh", "${path.module}/scripts/Get-KubeJoinCommand.ps1"]
  query = {
    ip_address = vsphere_virtual_machine.kubernetes_node.default_ip_address
    username   = var.local_user
    keyfile    = var.ssh_key_file
    filename   = var.k8s_join_cmd_output_file
  }
  depends_on = [vsphere_virtual_machine.kubernetes_node]
}

output "k8s_join_command" {
  value = var.k8s_master_node ? data.external.k8s_join_command[0].result.content : null
}