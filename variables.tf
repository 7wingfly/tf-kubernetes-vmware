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

variable "output_path" {
  type    = string
  default = "./cluster_files"
}

variable "azure_arc_tenant_id" {
  type        = string
  default     = ""
  description = "Azure Arc tenant ID."
}

variable "azure_arc_client_id" {
  type        = string
  default     = ""
  description = "Azure Arc client ID."
}

variable "azure_arc_client_secret" {
  type        = string
  default     = ""
  description = "Azure Arc client secret."
  sensitive   = true
}

variable "kubernetes_clusters" {
  type = list(object({
    name                      = string
    resource_reservation      = optional(bool, false)
    cpu_mhz_per_vcpu          = optional(number, null)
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
    azure_arc_connected       = optional(bool, false)
    azure_arc_subscription_id = optional(string, "00000000-0000-0000-0000-000000000000") # 7wingfly
    azure_arc_resource_group  = optional(string, "7wingfly")
    azure_arc_location        = optional(string, "uksouth")
    azure_arc_keyvault_csi    = optional(bool, true)
  }))
}

variable "cpu_mhz_per_vcpu" {
  type        = number
  default     = 2000
  description = "Default clock speed (MHz) assumed per vCPU when computing CPU reservations. Override per-cluster via kubernetes_clusters[].cpu_mhz_per_vcpu."
}

variable "cpu_reservation_percent" {
  type        = number
  default     = 50
  description = "Percentage of a worker node's nominal vCPU x MHz to actually reserve. A guaranteed floor of scheduling access doesn't require reserving 100% of nominal clock speed per vCPU, and reserving less makes the reservation fit on hosts that can't afford full allocation for every vCPU."
  validation {
    condition     = var.cpu_reservation_percent > 0 && var.cpu_reservation_percent <= 100
    error_message = "cpu_reservation_percent must be between 1 and 100."
  }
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
