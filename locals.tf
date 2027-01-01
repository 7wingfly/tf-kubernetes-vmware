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
      dns_add_clusterless       = c.dns_add_clusterless                                            # Delete this line if you don't use Windows DNS.
      dns_add_bare              = c.dns_add_bare                                                   # Delete this line if you don't use Windows DNS.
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

  # Delete domain_entries if you don't use Windows DNS.
  domain_entries = flatten([
    for c in local.clusters : concat([
      for domain in c.dns_domains : {
        cluster     = c
        domain      = trimspace(domain)
        labels      = split(".", trimspace(domain))
        clusterless = false
        bare        = false
      }
      ], c.dns_add_clusterless ? [
      for domain in c.dns_domains : {
        cluster     = c
        domain      = trimspace(domain)
        labels      = split(".", trimspace(domain))
        clusterless = true
        bare        = false
      }
      ] : [], c.dns_add_bare ? [
      for domain in c.dns_domains : {
        cluster     = c
        domain      = trimspace(domain)
        labels      = split(".", trimspace(domain))
        clusterless = false
        bare        = true
      }
      ] : [], c.dns_add_clusterless && c.dns_add_bare ? [
      for domain in c.dns_domains : {
        cluster     = c
        domain      = trimspace(domain)
        labels      = split(".", trimspace(domain))
        clusterless = true
        bare        = true
      }
    ] : [])
  ])

  # Delete app_domains if you don't use Windows DNS.
  app_domains = [
    for entry in local.domain_entries : {
      cluster_name = entry.cluster.name
      zone_name    = join(".", slice(entry.labels, length(entry.labels) - 2, length(entry.labels)))
      sub_domain   = length(entry.labels) > 2 ? join(".", slice(entry.labels, 0, length(entry.labels) - 2)) : ""
      name = (
        length(entry.labels) > 2
        ? "${entry.bare ? "" : "*."}${join(".", slice(entry.labels, 0, length(entry.labels) - 2))}${entry.clusterless ? "" : ".${lower(entry.cluster.name)}"}"
        : "${entry.bare ? "" : "*"}${entry.clusterless ? "" : "${entry.bare ? "" : "."}${lower(entry.cluster.name)}"}"
      )
      ip = split("-", entry.cluster.lb_ip_range)[0]
    }
  ]
}
