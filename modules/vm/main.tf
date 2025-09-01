resource "vsphere_virtual_machine" "kubernetes_node" {
  name                 = var.name
  resource_pool_id     = var.resource_pool_id
  datastore_id         = var.datastore_id
  guest_id             = "ubuntu64Guest"
  firmware             = var.firmware
  memory               = var.memory
  num_cpus             = var.num_cpus
  num_cores_per_socket = var.num_cores_per_socket
  host_system_id       = var.host_system_id
  enable_disk_uuid     = true
  enable_logging       = true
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
        host_name = var.name
        domain    = var.domain
        script_text = var.script_text == null ? templatefile("${path.module}/scripts/vm_init.sh", {
          script_version           = var.script_version
          local_user               = var.local_user
          git_branch               = var.k8s_install_git_branch
          k8s_role                 = var.k8s_master_node ? "master" : "worker"
          k8s_lb_ip_range          = var.k8s_lb_ip_range
          k8s_cni                  = var.k8s_cni
          k8s_master_ip            = var.k8s_master_ip
          k8s_token                = var.k8s_token
          k8s_cert_hash            = var.k8s_cert_hash
          k8s_join_cmd_output_file = var.k8s_join_cmd_output_file
        }) : var.script_text
      }
    }
  }
  tags = var.tags
  lifecycle {
    ignore_changes = [
      clone[0].customize[0].linux_options[0].script_text
    ]
    replace_triggered_by = [
      terraform_data.script_ver
    ]
  }
}

resource "terraform_data" "script_ver" {
  input = var.script_version
  triggers_replace = {
    script_version = var.script_version
  }
}

resource "windns_record" "dns_record" {
  depends_on = [vsphere_virtual_machine.kubernetes_node]
  type       = "A"
  zone_name  = "${var.domain}."
  name       = lower(var.name)
  records = [
    vsphere_virtual_machine.kubernetes_node.default_ip_address == null ? "127.0.0.1" : vsphere_virtual_machine.kubernetes_node.default_ip_address
  ]
}
