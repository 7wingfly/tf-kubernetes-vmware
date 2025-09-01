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

resource "vsphere_tag_category" "kubernetes_role" {
  name        = "K8s Node Role"
  cardinality = "SINGLE"
  description = "Indicates the role of the Kubernetes node"

  associable_types = [
    "VirtualMachine"
  ]
}

resource "vsphere_tag" "kubernetes_role_master" {
  name        = "Master"
  category_id = vsphere_tag_category.kubernetes_role.id
  description = "Kubernetes Master Node"
}

resource "vsphere_tag" "kubernetes_role_worker" {
  name        = "Worker"
  category_id = vsphere_tag_category.kubernetes_role.id
  description = "Kubernetes Worker Node"
}

resource "vsphere_tag_category" "kubernetes_cluster" {
  name        = "K8s Cluster"
  cardinality = "SINGLE"
  description = "Indicates the name of the Kubernetes cluster"

  associable_types = [
    "VirtualMachine",
    "ResourcePool",
    "VirtualApp",
    "Folder",
  ]
}

resource "vsphere_tag" "kubernetes_cluster" {
  for_each    = { for c in var.kubernetes_clusters : c.name => c }
  name        = each.key
  category_id = vsphere_tag_category.kubernetes_cluster.id
  description = "Kubernetes Cluster ${each.key}"
}