locals {
  # kubernetes_clusters with per-cluster nulls resolved to the top-level defaults.
  clusters = [
    for c in var.kubernetes_clusters : merge(c, {
      vmware_host               = coalesce(c.vmware_host, var.esxi_hostname)
      vmware_datastore          = coalesce(c.vmware_datastore, var.template_datastore)
      vmware_network            = coalesce(c.vmware_network, var.vsphere_network)
      vmware_cpi_region         = coalesce(c.vmware_cpi_region, var.vmware_cpi_region)
      vmware_cpi_zone           = coalesce(c.vmware_cpi_zone, var.vmware_cpi_zone)
      dns_domains               = c.dns_domains != null ? c.dns_domains : var.dns_wildcard_domains # Delete this line if you don't use Windows DNS.
      master_ip_cidr            = coalesce(c.master_ip_cidr, var.master_ip_cidr)
      master_gateway            = c.master_gateway != null ? c.master_gateway : var.master_gateway
      master_dns_servers        = c.master_dns_servers != null ? c.master_dns_servers : var.master_dns_servers
      master_mtu                = c.master_mtu != null ? c.master_mtu : var.master_mtu
      azure_arc_subscription_id = c.azure_arc_subscription_id != null ? c.azure_arc_subscription_id : var.azure_arc_subscription_id
      azure_arc_resource_group  = c.azure_arc_resource_group != null ? c.azure_arc_resource_group : var.azure_arc_resource_group
      azure_arc_location        = coalesce(c.azure_arc_location, var.azure_arc_location)
      azure_arc_acr_registry    = !c.azure_arc_connected ? "" : c.azure_arc_acr_registry != null ? c.azure_arc_acr_registry : var.azure_arc_acr_registry
    })
  ]

  clusters_by_name = { for c in local.clusters : c.name => c }

  workers = flatten([
    for c in local.clusters : [
      for i in range(c.worker_nodes) : {
        key     = "${c.name}-${i + 1}"
        cluster = c
        vm_name = "SRV-K8S-${upper(c.name)}-NODE${format("%02s", i + 1)}"
      }
    ]
  ])

  cluster_reservations = {
    for c in local.clusters : c.name => {
      vapp_cpu_mhz = c.resource_reservation ? (
        (c.master_node_cpus + (c.worker_nodes * c.worker_node_cpus))
        * coalesce(c.cpu_mhz_per_vcpu, var.cpu_mhz_per_vcpu)
        * var.cpu_reservation_percent / 100
      ) : 0
      vapp_memory_mb = c.resource_reservation ? (
        c.master_node_memory + (c.worker_nodes * c.worker_node_memory)
      ) : 0
      worker_cpu_mhz = c.resource_reservation ? (
        c.worker_node_cpus
        * coalesce(c.cpu_mhz_per_vcpu, var.cpu_mhz_per_vcpu)
        * var.cpu_reservation_percent / 100
      ) : 0
      worker_memory_mb = c.resource_reservation ? c.worker_node_memory : 0
      master_cpu_mhz = c.resource_reservation ? (
        c.master_node_cpus
        * coalesce(c.cpu_mhz_per_vcpu, var.cpu_mhz_per_vcpu)
        * var.cpu_reservation_percent / 100
      ) : 0
      master_memory_mb = c.resource_reservation ? c.master_node_memory : 0
    }
  }

  template_map = {}

  # Delete app_domains if you don't use Windows DNS.
  app_domains = flatten([
    for c in local.clusters : [
      for domain in c.dns_domains : {
        cluster_name = c.name
        zone_name    = domain
        name         = "*.${lower(c.name)}"
        ip           = split("-", c.lb_ip_range)[0]
      }
    ]
  ])
}
