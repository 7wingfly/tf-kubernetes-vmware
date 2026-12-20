locals {
  clusters_by_name = { for c in local.clusters : c.name => c }

  workers = flatten([
    for c in var.kubernetes_clusters : [
      for i in range(c.worker_nodes) : {
        key     = "${c.name}-${i + 1}"
        cluster = c
        vm_name = "SRV-K8S-${upper(c.name)}-NODE${format("%02s", i + 1)}"
      }
    ]
  ])

  cluster_reservations = {
    for c in var.kubernetes_clusters : c.name => {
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
  app_domains = flatten([
    for c in var.kubernetes_clusters : [
      for domain in c.dns_domains : {
        cluster_name = c.name
        zone_name    = domain
        name         = "*.${lower(c.name)}"
        ip           = split("-", c.lb_ip_range)[0]
      }
    ]
  ])
}