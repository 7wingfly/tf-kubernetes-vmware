output "vm_master_ip" {
  value = { for name, m in module.kubernetes_node_master : name => m.vm_ip }
}

output "vm_worker_ip" {
  value = { for name, m in module.kubernetes_node_worker : name => m.vm_ip }
}

output "k8s_join_command" {
  value     = { for name, m in module.kubernetes_node_master : name => m.k8s_join_command }
  sensitive = true
}

output "k8s_kube_config" {
  value     = { for name, m in module.kubernetes_node_master : name => m.k8s_kube_config }
  sensitive = true
}
