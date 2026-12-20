data "vsphere_datacenter" "datacenter" {
  name = "Datacenter"
}

data "vsphere_datastore" "datastore" {
  for_each      = local.clusters_by_name
  name          = each.value.vmware_datastore
  datacenter_id = data.vsphere_datacenter.datacenter.id
}

data "vsphere_host" "host" {
  for_each      = local.clusters_by_name
  name          = each.value.vmware_host
  datacenter_id = data.vsphere_datacenter.datacenter.id
}

data "vsphere_resource_pool" "pool" {
  for_each      = local.clusters_by_name
  name          = "${each.value.vmware_host}/Resources"
  datacenter_id = data.vsphere_datacenter.datacenter.id
}

data "vsphere_network" "network" {
  name          = "VM Network"
  datacenter_id = data.vsphere_datacenter.datacenter.id
}

data "vsphere_virtual_machine" "template_ubuntu_24_04" {
  name          = "template-ubuntu-24-04"
  datacenter_id = data.vsphere_datacenter.datacenter.id
}
