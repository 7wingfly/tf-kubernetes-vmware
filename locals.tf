locals {
  workers = flatten([
    for c in var.kubernetes_clusters : [
      for i in range(c.worker_nodes) : {
        key     = "${c.name}-${i + 1}"
        cluster = c
        vm_name = "SRV-K8S-${upper(c.name)}-NODE${format("%02s", i + 1)}"
      }
    ]
  ])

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