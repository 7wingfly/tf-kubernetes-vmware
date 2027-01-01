resource "vsphere_folder" "folder_kubernetes" {
  for_each      = local.clusters_by_name
  path          = "${trimsuffix(var.vsphere_folder_path, "/")}/${each.value.name}"
  type          = "vm"
  datacenter_id = data.vsphere_datacenter.datacenter.id
  tags = [
    vsphere_tag.management.id,
    vsphere_tag.kubernetes_cluster[each.key].id
  ]
}

resource "vsphere_vapp_container" "vapp_kubernetes" {
  for_each                = local.clusters_by_name
  name                    = "Kubernetes - ${each.key}"
  parent_folder_id        = vsphere_folder.folder_kubernetes[each.key].id
  parent_resource_pool_id = data.vsphere_resource_pool.pool[each.key].id
  cpu_reservation         = local.cluster_reservations[each.key].vapp_cpu_mhz
  memory_reservation      = local.cluster_reservations[each.key].vapp_memory_mb
  tags = [
    vsphere_tag.management.id,
    vsphere_tag.kubernetes_cluster[each.key].id
  ]
}

module "kubernetes_node_master" {
  for_each             = local.clusters_by_name
  source               = "./modules/vm"
  name                 = "SRV-K8S-${upper(each.key)}-MASTER"
  domain               = var.dns_domain
  memory               = each.value.master_node_memory
  num_cpus             = each.value.master_node_cpus
  num_cores_per_socket = each.value.master_node_cores_per_cpu
  cpu_reservation      = local.cluster_reservations[each.key].master_cpu_mhz
  memory_reservation   = local.cluster_reservations[each.key].master_memory_mb
  resource_pool_id     = vsphere_vapp_container.vapp_kubernetes[each.key].id
  datastore_id         = data.vsphere_datastore.datastore[each.key].id
  host_system_id       = data.vsphere_host.host[each.key].id
  network_id           = data.vsphere_network.network[each.key].id
  template_uuid        = try(local.template_map[each.key], data.vsphere_virtual_machine.template_ubuntu_24_04.id)
  disks = [
    {
      disk_mode        = "persistent"
      size             = 128
      thin_provisioned = true
    },
    {
      disk_mode        = "independent_persistent"
      size             = 512
      thin_provisioned = true
  }]
  tags = [
    vsphere_tag.management.id,
    vsphere_tag.kubernetes_role_master.id,
    vsphere_tag.kubernetes_cluster[each.key].id,
    vsphere_tag.k8s_region[each.value.vmware_cpi_region].id,
    vsphere_tag.k8s_zone[each.value.vmware_cpi_zone].id
  ]
  primary_ip_address                  = each.value.master_ip
  additional_ip_addresses             = each.value.master_additional_ips
  ip_cidr                             = each.value.master_ip_cidr
  ip_gateway                          = each.value.master_gateway
  dns_servers                         = each.value.master_dns_servers
  mtu                                 = each.value.master_mtu
  cluster_build                       = each.value.cluster_build
  ssh_username                        = var.ssh_username
  ssh_key_file                        = var.ssh_key_file
  k8s_output_path                     = var.output_path
  k8s_version                         = each.value.k8s_version
  k8s_cluster_name                    = each.value.name
  k8s_master_node                     = true
  k8s_load_balancer                   = each.value.load_balancer
  k8s_load_balancer_mode              = each.value.load_balancer_mode
  k8s_load_balancer_ip_range          = each.value.lb_ip_range
  k8s_bgp_peer_address                = each.value.bgp_peer_address
  k8s_bgp_peer_asn                    = each.value.bgp_peer_asn
  k8s_cni                             = each.value.cni
  k8s_cni_options                     = each.value.cni_options
  k8s_install_git_branch              = each.value.k8s_install_git_branch
  k8s_allow_master_schedule           = each.value.worker_nodes == 0
  k8s_vmware_csi_install              = each.value.vmware_csi_install
  k8s_vmware_cpi_install              = each.value.vmware_cpi_install
  k8s_vmware_csi_cpi_vcenter_hostname = var.vsphere_server
  k8s_vmware_csi_cpi_vcenter_username = var.kube_username
  k8s_vmware_csi_cpi_vcenter_password = var.kube_password
  k8s_vmware_cpi_region_tag_category  = vsphere_tag_category.k8s_region.name
  k8s_vmware_cpi_zone_tag_category    = vsphere_tag_category.k8s_zone.name
  k8s_vmware_cpi_region_tag           = each.value.vmware_cpi_region
  k8s_vmware_cpi_zone_tag             = each.value.vmware_cpi_zone
  flux_install                        = each.value.flux_install
  flux_git_org                        = var.flux_git_https_username
  flux_git_repo                       = each.value.flux_git_repo
  flux_git_branch                     = each.value.flux_git_branch
  flux_git_path                       = each.value.flux_git_path == null ? "clusters/${each.value.name}" : each.value.flux_git_path
  flux_git_https_username             = var.flux_git_https_username
  flux_git_https_password             = var.flux_git_https_password
  azure_arc_connected                 = each.value.azure_arc_connected
  azure_arc_tenant_id                 = var.azure_arc_tenant_id
  azure_arc_client_id                 = var.azure_arc_client_id
  azure_arc_client_secret             = var.azure_arc_client_secret
  azure_arc_subscription_id           = each.value.azure_arc_subscription_id
  azure_arc_resource_group            = each.value.azure_arc_resource_group
  azure_arc_location                  = each.value.azure_arc_location
  azure_arc_keyvault_csi              = each.value.azure_arc_keyvault_csi
}

module "kubernetes_node_worker" {
  for_each             = { for w in local.workers : w.key => w }
  depends_on           = [module.kubernetes_node_master]
  source               = "./modules/vm"
  name                 = each.value.vm_name
  domain               = var.dns_domain
  memory               = each.value.cluster.worker_node_memory
  num_cpus             = each.value.cluster.worker_node_cpus
  num_cores_per_socket = each.value.cluster.worker_node_cores_per_cpu
  cpu_reservation      = local.cluster_reservations[each.value.cluster.name].worker_cpu_mhz
  memory_reservation   = local.cluster_reservations[each.value.cluster.name].worker_memory_mb
  resource_pool_id     = vsphere_vapp_container.vapp_kubernetes[each.value.cluster.name].id
  datastore_id         = data.vsphere_datastore.datastore[each.value.cluster.name].id
  host_system_id       = data.vsphere_host.host[each.value.cluster.name].id
  network_id           = data.vsphere_network.network[each.value.cluster.name].id
  template_uuid        = try(local.template_map[each.value.cluster.name], data.vsphere_virtual_machine.template_ubuntu_24_04.id)
  tags = [
    vsphere_tag.management.id,
    vsphere_tag.kubernetes_role_worker.id,
    vsphere_tag.kubernetes_cluster[each.value.cluster.name].id,
    vsphere_tag.k8s_region[each.value.cluster.vmware_cpi_region].id,
    vsphere_tag.k8s_zone[each.value.cluster.vmware_cpi_zone].id
  ]
  cluster_build                       = each.value.cluster.cluster_build
  ssh_username                        = var.ssh_username
  ssh_key_file                        = var.ssh_key_file
  k8s_output_path                     = var.output_path
  k8s_cluster_name                    = each.value.cluster.name
  k8s_version                         = module.kubernetes_node_master[each.value.cluster.name].k8s_installed_version
  k8s_join_ip                         = module.kubernetes_node_master[each.value.cluster.name].vm_ip
  k8s_join_token                      = module.kubernetes_node_master[each.value.cluster.name].k8s_join_token
  k8s_join_cert_hash                  = module.kubernetes_node_master[each.value.cluster.name].k8s_join_cert_hash
  k8s_install_git_branch              = each.value.cluster.k8s_install_git_branch
  k8s_vmware_csi_install              = each.value.cluster.vmware_csi_install
  k8s_vmware_cpi_install              = each.value.cluster.vmware_cpi_install
  k8s_vmware_csi_cpi_vcenter_hostname = var.vsphere_server
  k8s_vmware_csi_cpi_vcenter_username = var.kube_username
  k8s_vmware_csi_cpi_vcenter_password = var.kube_password
  k8s_vmware_cpi_region_tag_category  = vsphere_tag_category.k8s_region.name
  k8s_vmware_cpi_zone_tag_category    = vsphere_tag_category.k8s_zone.name
  k8s_vmware_cpi_region_tag           = each.value.cluster.vmware_cpi_region
  k8s_vmware_cpi_zone_tag             = each.value.cluster.vmware_cpi_zone
  azure_arc_tenant_id                 = var.azure_arc_tenant_id
  azure_arc_acr_registry              = each.value.cluster.azure_arc_acr_registry
}

# Remove this resource if you don't use Windows DNS.
resource "windns" "wc_gateway" {
  for_each    = { for entry in local.app_domains : lower("${entry.name}${entry.name != "" ? "." : ""}${entry.zone_name}") => entry }
  record_name = each.value.name != "" ? each.value.name : "'@'"
  record_type = "A"
  zone_name   = each.value.zone_name
  ipv4address = each.value.ip
}

resource "null_resource" "cluster_pdb_cleanup" {
  for_each   = local.clusters_by_name
  depends_on = [module.kubernetes_node_master, module.kubernetes_node_worker]

  triggers = {
    kube_config = "${var.output_path}/kube_config/${lower(each.key)}.conf"
  }

  provisioner "local-exec" {
    when        = destroy
    interpreter = ["pwsh", "-Command"]
    command     = "kubectl delete pdb --all --all-namespaces --kubeconfig ${self.triggers.kube_config}"
    on_failure  = continue
  }
}