variable "vsphere_server" {
  type = string
}

variable "vsphere_username" {
  type = string
}

variable "vsphere_password" {
  type      = string
  sensitive = true
}

variable "esxi_hostname" {
  type = string
}

variable "datastore" {
  type = string
}

variable "kubernetes_clusters" {
  type = list(object({
    name           = string
    nodes          = number
    lb_ip_range    = string
    cni            = string
    script_version = string
  }))
}

variable "win_dns_domain" {
  type = string
}

variable "win_dns_server" {
  type = string
}

variable "win_dns_username" {
  type = string
}

variable "win_dns_password" {
  type      = string
  sensitive = true
}
