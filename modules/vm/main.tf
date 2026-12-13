resource "vsphere_virtual_machine" "kubernetes_node" {
  name                 = var.name
  resource_pool_id     = var.resource_pool_id
  datastore_id         = var.datastore_id
  guest_id             = "ubuntu64Guest"
  firmware             = var.firmware
  memory               = var.memory
  num_cpus             = var.num_cpus
  num_cores_per_socket = var.num_cores_per_socket
  cpu_reservation      = var.cpu_reservation
  memory_reservation   = var.memory_reservation
  host_system_id       = var.host_system_id
  enable_disk_uuid     = true
  enable_logging       = true
  nested_hv_enabled    = true
  network_interface {
    network_id   = var.network_id
    adapter_type = "vmxnet3"
  }
  dynamic "disk" {
    for_each = { for i, d in var.disks : i => d }
    content {
      unit_number      = disk.key
      label            = "Hard disk ${disk.key + 1}"
      size             = disk.value.size
      eagerly_scrub    = false
      thin_provisioned = disk.value.thin_provisioned
      disk_mode        = disk.value.disk_mode
    }
  }
  cdrom {
    datastore_id = var.datastore_id
    path         = "ISOs/ubuntu-24.04.2-live-server-amd64.iso"
  }
  clone {
    template_uuid = var.template_uuid
    customize {
      network_interface {}
      linux_options {
        host_name = lower(var.name)
        domain    = var.domain
        script_text = templatefile("${path.module}/scripts/vm_init.sh", {
          # All node vars
          script_version = var.script_version
          local_user     = var.ssh_username
          git_branch     = var.k8s_install_git_branch
          k8s_role       = var.k8s_master_node ? "master" : "worker"
          k8s_version    = var.k8s_version

          # IP address vars
          primary_ip_address      = var.primary_ip_address
          additional_ip_addresses = length(var.additional_ip_addresses) > 0 ? join(",", var.additional_ip_addresses) : ""
          ip_cidr                 = var.ip_cidr
          dns_search_domain       = var.domain

          # VMware CPI/CSI vars
          k8s_vmware_csi_install              = var.k8s_vmware_csi_install
          k8s_vmware_cpi_install              = var.k8s_vmware_cpi_install
          k8s_vmware_csi_cpi_vcenter_hostname = var.k8s_vmware_csi_cpi_vcenter_hostname
          k8s_vmware_csi_cpi_vcenter_username = var.k8s_vmware_csi_cpi_vcenter_username
          k8s_vmware_csi_cpi_vcenter_password = var.k8s_vmware_csi_cpi_vcenter_password
          k8s_vmware_cpi_region_tag_category  = var.k8s_vmware_cpi_region_tag_category
          k8s_vmware_cpi_zone_tag_category    = var.k8s_vmware_cpi_zone_tag_category
          k8s_vmware_cpi_region_tag           = var.k8s_vmware_cpi_region_tag
          k8s_vmware_cpi_zone_tag             = var.k8s_vmware_cpi_zone_tag

          # Master node vars
          k8s_allow_master_schedule  = var.k8s_allow_master_schedule
          k8s_cluster_name           = lower(var.k8s_cluster_name)
          k8s_cni                    = var.k8s_cni
          k8s_cni_options            = var.k8s_cni_options
          k8s_load_balancer          = var.k8s_load_balancer
          k8s_load_balancer_ip_range = var.k8s_load_balancer_ip_range

          # Worker node vars
          k8s_join_ip        = var.k8s_join_ip
          k8s_join_token     = var.k8s_join_token
          k8s_join_cert_hash = var.k8s_join_cert_hash

          # Flux vars
          flux_install            = var.flux_install
          flux_git_org            = var.flux_git_org
          flux_git_repo           = var.flux_git_repo
          flux_git_branch         = var.flux_git_branch
          flux_git_path           = lower(var.flux_git_path)
          flux_git_https_username = var.flux_git_https_username
          flux_git_https_password = var.flux_git_https_password
          flux_sealed_secrets_cert = (length(data.local_sensitive_file.flux_sealed_secrets_cert_backup)
            > 0 ? base64encode(data.local_sensitive_file.flux_sealed_secrets_cert_backup[0].content)
          : "")

          # Azure Arc vars
          azure_arc_connected       = var.azure_arc_connected
          azure_arc_tenant_id       = var.azure_arc_tenant_id
          azure_arc_client_id       = var.azure_arc_client_id
          azure_arc_client_secret   = var.azure_arc_client_secret          
          azure_arc_subscription_id = var.azure_arc_subscription_id
          azure_arc_resource_group  = var.azure_arc_resource_group
          azure_arc_location        = var.azure_arc_location
          azure_arc_keyvault_csi    = var.azure_arc_keyvault_csi
          azure_arc_resource_name   = local.azure_arc_resource_name
        })
      }
    }
  }
  tags = var.tags
  lifecycle {
    ignore_changes = [
      clone[0].customize[0].linux_options[0].script_text,
      disk
    ]
    replace_triggered_by = [
      terraform_data.script_ver,
      terraform_data.k8s_cni
    ]
  }
}

resource "terraform_data" "script_ver" {
  input = var.script_version
  triggers_replace = {
    script_version = var.script_version
  }
}

resource "terraform_data" "k8s_cni" {
  input = var.k8s_cni
  triggers_replace = {
    k8s_cni = var.k8s_cni
  }
}

resource "windns" "dns_record" {
  depends_on  = [vsphere_virtual_machine.kubernetes_node]
  record_name = lower(var.name)
  record_type = "A"
  zone_name   = var.domain
  ipv4address = var.primary_ip_address != "" ? var.primary_ip_address : (vsphere_virtual_machine.kubernetes_node.default_ip_address != "" ? vsphere_virtual_machine.kubernetes_node.default_ip_address : "0.0.0.0")
}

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

resource "local_sensitive_file" "kube_config" {
  count          = var.k8s_master_node ? 1 : 0
  depends_on     = [vsphere_virtual_machine.kubernetes_node]
  content_base64 = data.external.k8s_kube_config[0].result.content
  filename       = local.kube_config_file
}
