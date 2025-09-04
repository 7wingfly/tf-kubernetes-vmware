resource "vsphere_folder" "folder_kubernetes" {
  for_each      = { for c in var.kubernetes_clusters : c.name => c }
  path          = "/Production/Servers/Linux/Kubernetes/${each.value.name}"
  type          = "vm"
  datacenter_id = data.vsphere_datacenter.datacenter.id
  tags = [
    vsphere_tag.management.id,
    vsphere_tag.kubernetes_cluster[each.key].id
  ]
}

resource "vsphere_vapp_container" "vapp_kubernetes" {
  for_each                = { for c in var.kubernetes_clusters : c.name => c }
  name                    = "Kubernetes - ${each.key}"
  parent_folder_id        = vsphere_folder.folder_kubernetes[each.key].id
  parent_resource_pool_id = data.vsphere_resource_pool.pool.id
  tags = [
    vsphere_tag.management.id,
    vsphere_tag.kubernetes_cluster[each.key].id
  ]
}

module "kubernetes_node_master" {
  for_each         = { for c in var.kubernetes_clusters : c.name => c }
  source           = "./modules/vm"
  firmware         = can(regex("Green|Blue", each.key)) ? "bios" : "efi"
  name             = "SRV-K8S-${upper(each.key)}-MASTER"
  domain           = var.win_dns_domain
  resource_pool_id = vsphere_vapp_container.vapp_kubernetes[each.key].id
  datastore_id     = data.vsphere_datastore.datastore.id
  host_system_id   = data.vsphere_host.host.id
  network_id       = data.vsphere_network.network.id
  template_uuid    = try(local.template_map[each.key], data.vsphere_virtual_machine.template_ubuntu_24_04.id)
  disks = [
    {
      disk_mode = "persistent"
      size      = can(regex("Red", each.key)) ? 256 : 128
    },
    {
      disk_mode = "independent_persistent"
      size      = can(regex("Red", each.key)) ? 256 : 512
  }]
  tags = [
    vsphere_tag.management.id,
    vsphere_tag.kubernetes_role_master.id,
    vsphere_tag.kubernetes_cluster[each.key].id
  ]
  script_version         = each.value.script_version
  k8s_master_node        = true
  k8s_lb_ip_range        = each.value.lb_ip_range
  k8s_cni                = each.value.cni
  k8s_install_git_branch = each.value.k8s_install_git_branch
}

module "kubernetes_node_worker" {
  for_each             = { for w in local.workers : w.key => w }
  depends_on           = [module.kubernetes_node_master]
  source               = "./modules/vm"
  firmware             = each.value.cluster == "Green" ? "bios" : "efi" # TEMPORARY. REMOVE AFTER NEW CLUSTERS
  name                 = each.value.vm_name
  domain               = var.win_dns_domain
  memory               = 6144
  num_cpus             = 4
  num_cores_per_socket = 4
  resource_pool_id     = vsphere_vapp_container.vapp_kubernetes[each.value.cluster].id
  datastore_id         = data.vsphere_datastore.datastore.id
  host_system_id       = data.vsphere_host.host.id
  network_id           = data.vsphere_network.network.id
  template_uuid        = try(local.template_map[each.value.cluster], data.vsphere_virtual_machine.template_ubuntu_24_04.id)
  tags = [
    vsphere_tag.management.id,
    vsphere_tag.kubernetes_role_worker.id,
    vsphere_tag.kubernetes_cluster[each.value.cluster].id
  ]
  script_version         = each.value.script_version
  k8s_cluster_name       = each.value.cluster
  k8s_join_ip            = module.kubernetes_node_master[each.value.cluster].vm_ip
  k8s_join_token         = module.kubernetes_node_master[each.value.cluster].k8s_join_token
  k8s_join_cert_hash     = module.kubernetes_node_master[each.value.cluster].k8s_join_cert_hash
  k8s_install_git_branch = each.value.k8s_install_git_branch
}

resource "local_file" "kube_config" {
  for_each       = { for c in var.kubernetes_clusters : c.name => c }
  content_base64 = module.kubernetes_node_master[each.key].k8s_kube_config
  filename       = "kube_config/${lower(each.key)}.conf"
}