resource "vsphere_tag_category" "management" {
  name        = "Management Tool"
  cardinality = "SINGLE"
  description = "Indicates the tool managing the object"

  associable_types = [
    "VirtualMachine",
    "ResourcePool",
    "VirtualApp",
    "Folder",
  ]
}

resource "vsphere_tag" "management" {
  name        = "Terraform"
  category_id = vsphere_tag_category.management.id
  description = "Managed by Terraform"
}

resource "vsphere_tag_category" "k8s_region" {
  name        = "k8s-region"
  cardinality = "SINGLE"
  description = "Kubernetes region"

  associable_types = [
    "ClusterComputeResource",
    "Datacenter",
    "VirtualMachine",
    "ResourcePool",
    "VirtualApp",
    "Folder",
  ]
}

resource "vsphere_tag" "k8s_region" {
  for_each    = { for region in toset([for c in var.kubernetes_clusters : c.vmware_cpi_region]) : region => region }
  name        = each.key
  category_id = vsphere_tag_category.k8s_region.id
  description = "Kubernetes Cluster in ${each.key} region."
}

resource "vsphere_tag_category" "k8s_zone" {
  name        = "k8s-zone"
  cardinality = "SINGLE"
  description = "Kubernetes zone"

  associable_types = [
    "ClusterComputeResource",
    "Datacenter",
    "VirtualMachine",
    "ResourcePool",
    "VirtualApp",
    "Folder",
  ]
}

resource "vsphere_tag" "k8s_zone" {
  for_each    = { for zone in toset([for c in var.kubernetes_clusters : c.vmware_cpi_zone]) : zone => zone }
  name        = each.key
  category_id = vsphere_tag_category.k8s_zone.id
  description = "Kubernetes Cluster in ${each.key} zone."
}

resource "vsphere_tag_category" "kubernetes_role" {
  name        = "k8s-node-role"
  cardinality = "SINGLE"
  description = "Indicates the role of the Kubernetes node"

  associable_types = [
    "VirtualMachine"
  ]
}

resource "vsphere_tag" "kubernetes_role_master" {
  name        = "master"
  category_id = vsphere_tag_category.kubernetes_role.id
  description = "Kubernetes Master Node"
}

resource "vsphere_tag" "kubernetes_role_worker" {
  name        = "worker"
  category_id = vsphere_tag_category.kubernetes_role.id
  description = "Kubernetes Worker Node"
}

resource "vsphere_tag_category" "kubernetes_cluster" {
  name        = "k8s-cluster-name"
  cardinality = "SINGLE"
  description = "Indicates the name of the Kubernetes cluster"

  associable_types = [
    "VirtualMachine",
    "ResourcePool",
    "VirtualApp",
    "Folder",
    "StoragePod",
    "Datastore"
  ]
}

resource "vsphere_tag" "kubernetes_cluster" {
  for_each    = { for c in var.kubernetes_clusters : c.name => c }
  name        = each.key
  category_id = vsphere_tag_category.kubernetes_cluster.id
  description = "Kubernetes Cluster ${each.key}"
}