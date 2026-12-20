# Runs when a worker node is destroyed. Drains the node from the cluster and deletes it from the cluster.
resource "null_resource" "drain_node" {
  count      = var.k8s_master_node ? 0 : 1
  depends_on = [vsphere_virtual_machine.kubernetes_node, local_sensitive_file.kube_config]
  triggers = {
    node_name   = lower(var.name)
    kube_config = local.kube_config_file
  }
  provisioner "local-exec" {
    when        = destroy
    interpreter = ["pwsh", "-Command"]
    command     = <<-EOT
      kubectl get node ${self.triggers.node_name} --kubeconfig ${self.triggers.kube_config}
      if ($?) {
        kubectl cordon ${self.triggers.node_name} --kubeconfig ${self.triggers.kube_config}
        kubectl drain ${self.triggers.node_name} --ignore-daemonsets --delete-emptydir-data --force --kubeconfig ${self.triggers.kube_config}
        kubectl delete node ${self.triggers.node_name} --kubeconfig ${self.triggers.kube_config}
      }      
    EOT
    on_failure  = continue
  }
}

# Runs when a master node is destroyed. Deletes the azure arc resource if the cluster is connected to Azure Arc.
resource "null_resource" "azure_arc_cleanup" {
  count      = var.k8s_master_node && var.azure_arc_connected ? 1 : 0
  depends_on = [vsphere_virtual_machine.kubernetes_node, local_sensitive_file.kube_config]
  triggers = {
    cluster_name    = local.azure_arc_resource_name
    subscription_id = var.azure_arc_subscription_id
    resource_group  = var.azure_arc_resource_group
    location        = var.azure_arc_location
    tenant_id       = var.azure_arc_tenant_id
    client_id       = var.azure_arc_client_id
    client_secret   = var.azure_arc_client_secret
    kube_config     = local.kube_config_file
    vm_id           = vsphere_virtual_machine.kubernetes_node.id
  }
  provisioner "local-exec" {
    when        = destroy
    interpreter = ["pwsh", "-Command"]
    command     = <<-EOT
      kubectl delete pdb azure-wi-webhook-controller-manager --namespace arc-workload-identity --kubeconfig ${self.triggers.kube_config}
      kubectl scale deployment --all --replicas=0 --namespace azure-arc --kubeconfig ${self.triggers.kube_config}
      kubectl wait --for=delete pod --all --namespace azure-arc --timeout=120s --kubeconfig ${self.triggers.kube_config}
      $tokenResponse = Invoke-RestMethod -Method Post -Uri ([Uri]::new("https://login.microsoftonline.com/${self.triggers.tenant_id}/oauth2/token")) -ContentType "application/x-www-form-urlencoded" -Body @{
        grant_type    = "client_credentials"
        client_id     = "${self.triggers.client_id}"
        client_secret = "${self.triggers.client_secret}"
        resource      = "https://management.azure.com/"
      }
      $accessToken = $tokenResponse.access_token
      $arcResourceId = "/subscriptions/${self.triggers.subscription_id}/resourceGroups/${self.triggers.resource_group}/providers/Microsoft.Kubernetes/connectedClusters/${self.triggers.cluster_name}"
      Invoke-RestMethod -Method Delete -Uri ([Uri]::new("https://management.azure.com$($arcResourceId)?api-version=2024-01-01")) -Headers @{ Authorization = "Bearer $accessToken" }
    EOT
    on_failure  = continue
  }
}
