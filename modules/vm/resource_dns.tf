# Delete this file if you don't use Windows DNS.
resource "windns" "dns_record" {
  depends_on  = [vsphere_virtual_machine.kubernetes_node]
  record_name = lower(var.name)
  record_type = "A"
  zone_name   = var.domain
  ipv4address = var.primary_ip_address != "" ? var.primary_ip_address : (vsphere_virtual_machine.kubernetes_node.default_ip_address != "" ? vsphere_virtual_machine.kubernetes_node.default_ip_address : "0.0.0.0")
}