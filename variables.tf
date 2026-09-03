variable "terraform_username" {
  type = string
}

variable "terraform_password" {
  type      = string
  sensitive = true
}

variable "kube_username" {
  type = string
}

variable "kube_password" {
  type      = string
  sensitive = true
}

variable "vsphere_server" {
  type = string
}

variable "esxi_hostname" {
  type = string
}

variable "template_datastore" {
  type = string
}

variable "ssh_username" {
  type = string
}

variable "ssh_key_file" {
  type = string
}

variable "kubernetes_clusters" {
  type = list(object({
    name                      = string
    master_node_cpus          = optional(number, 4)
    master_node_cores_per_cpu = optional(number, 4)
    master_node_memory        = optional(number, 6144)
    master_ip                 = string
    master_additional_ips     = optional(list(string), [])
    worker_nodes              = optional(number, 0)
    worker_node_cpus          = optional(number, 8)
    worker_node_cores_per_cpu = optional(number, 8)
    worker_node_memory        = optional(number, 8192)
    lb_ip_range               = string
    cni                       = string
    cni_options               = optional(string, "")
    load_balancer             = optional(string, "metallb")
    script_version            = optional(string, "1.2")
    k8s_version               = optional(string, "latest")
    k8s_install_git_branch    = optional(string, "main")
    flux_install              = optional(bool, false)
    flux_git_path             = optional(string, null)
    flux_git_branch           = optional(string, "main")
    flux_git_repo             = optional(string, "GitOps")
    vmware_csi_install        = optional(bool, false)
    vmware_cpi_install        = optional(bool, false)
    vmware_cpi_region         = optional(string, "St.Neots")
    vmware_cpi_zone           = optional(string, "Library")
    vmware_host               = optional(string, "srv-esxi05.7wingfly.net")
    vmware_datastore          = optional(string, "SRV-ESXi05:DS1")
    dns_domains               = optional(list(string), ["jitty.io"])
  }))
}

variable "win_dns_domain" {
  type = string
}

variable "win_dns_server" {
  type = string
}

variable "flux_git_https_username" {
  type = string
}

variable "flux_git_https_password" {
  type      = string
  sensitive = true
}
