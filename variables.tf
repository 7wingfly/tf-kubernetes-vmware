################################################################################
# Credentials
################################################################################

variable "terraform_username" {
  type        = string
  description = "Account used by Terraform for vCenter and (if used) Windows DNS."
}

variable "terraform_password" {
  type      = string
  sensitive = true
}

variable "kube_username" {
  type        = string
  description = "vCenter account passed into the cluster for the vSphere CPI/CSI drivers."
}

variable "kube_password" {
  type      = string
  sensitive = true
}

variable "ssh_username" {
  type        = string
  description = "User created in the VM template, used for SSH into the nodes."
}

variable "ssh_key_file" {
  type        = string
  description = "Path to the private key authorised for ssh_username on the VM template."
}

################################################################################
# vSphere environment
################################################################################

variable "vsphere_server" {
  type        = string
  description = "vCenter hostname."
}

variable "vsphere_allow_unverified_ssl" {
  type        = bool
  default     = true
  description = "Skip TLS verification of the vCenter certificate."
}

variable "vsphere_datacenter" {
  type        = string
  default     = "Datacenter"
  description = "Name of the vSphere datacenter."
}

variable "vsphere_network" {
  type        = string
  default     = "VM Network"
  description = "Default port group to connect nodes to. Override per cluster with kubernetes_clusters[].vmware_network."
}

variable "vsphere_folder_path" {
  type        = string
  default     = "Kubernetes"
  description = "VM folder under which a sub-folder is created per cluster."
}

variable "vm_template_name" {
  type        = string
  description = "Name of the Ubuntu VM template the nodes are cloned from."
}

variable "esxi_hostname" {
  type        = string
  description = "Default ESXi host to place VMs on. Override per cluster with kubernetes_clusters[].vmware_host."
}

variable "template_datastore" {
  type        = string
  description = "Default datastore to place VMs on. Override per cluster with kubernetes_clusters[].vmware_datastore."
}

variable "vmware_cpi_region" {
  type        = string
  default     = "region-1"
  description = "Default k8s-region tag (topology.kubernetes.io/region). Override per cluster."
}

variable "vmware_cpi_zone" {
  type        = string
  default     = "zone-1"
  description = "Default k8s-zone tag (topology.kubernetes.io/zone). Override per cluster."
}

variable "output_path" {
  type        = string
  default     = "./cluster_files"
  description = "Local directory for kubeconfigs, Sealed Secrets certs and backups."
}

################################################################################
# Node DNS domain
################################################################################

variable "dns_domain" {
  type        = string
  description = "DNS domain of the nodes, also used as the master nodes' search domain. If Windows DNS is used, node A records are created in this zone."
}

################################################################################
# Master node networking (workers use DHCP)
################################################################################

variable "master_ip_cidr" {
  type        = string
  default     = "24"
  description = "Prefix length of the master nodes' static IPs. Override per cluster."
}

variable "master_gateway" {
  type        = string
  default     = ""
  description = "Default gateway for master nodes. Empty = use the gateway provided by DHCP at first boot. Override per cluster."
}

variable "master_dns_servers" {
  type        = list(string)
  default     = []
  description = "DNS servers for master nodes. Empty = use the DNS servers provided by DHCP at first boot. Override per cluster."
}

variable "master_mtu" {
  type        = number
  default     = null
  description = "MTU for master nodes, e.g. 9000 for jumbo frames. null = interface default. Override per cluster."
}

################################################################################
# Windows DNS (Remove this section if you don't use Windows DNS)
################################################################################

variable "win_dns_server" {
  type        = string
  description = "Windows DNS server (reachable over SSH) managed by the windns provider."
}

variable "dns_wildcard_domains" {
  type        = list(string)
  default     = []
  description = "Default zones in which a *.<cluster> wildcard A record pointing at the first load balancer IP is created. Override per cluster with kubernetes_clusters[].dns_domains."
}

################################################################################
# Flux
################################################################################

variable "flux_git_https_username" {
  type        = string
  default     = ""
  description = "GitHub user/org that owns the Flux repo."
}

variable "flux_git_https_password" {
  type        = string
  default     = ""
  sensitive   = true
  description = "GitHub PAT used by Flux."
}

################################################################################
# Azure Arc
################################################################################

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

variable "azure_arc_subscription_id" {
  type        = string
  default     = ""
  description = "Default Azure subscription for Arc-connected clusters. Override per cluster."
}

variable "azure_arc_resource_group" {
  type        = string
  default     = ""
  description = "Default resource group for Arc-connected clusters. Override per cluster."
}

variable "azure_arc_location" {
  type        = string
  default     = "uksouth"
  description = "Default Azure region for Arc-connected clusters. Override per cluster."
}

variable "azure_arc_acr_registry" {
  type        = string
  default     = ""
  description = "Default Azure Container Registry that Arc-connected clusters can pull images from using workload identity. Override per cluster."
}

################################################################################
# Resource reservations
################################################################################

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

################################################################################
# Clusters - see EXAMPLES.md
################################################################################

variable "kubernetes_clusters" {
  description = "Clusters to build. Attributes left null fall back to the top-level variable of the same purpose. See EXAMPLES.md."
  type = list(object({
    name                      = string
    resource_reservation      = optional(bool, false)
    cpu_mhz_per_vcpu          = optional(number, null)
    master_node_cpus          = optional(number, 4)
    master_node_cores_per_cpu = optional(number, 4)
    master_node_memory        = optional(number, 6144)
    master_ip                 = string
    master_additional_ips     = optional(list(string), [])
    master_ip_cidr            = optional(string, null)       # falls back to var.master_ip_cidr
    master_gateway            = optional(string, null)       # falls back to var.master_gateway
    master_dns_servers        = optional(list(string), null) # falls back to var.master_dns_servers
    master_mtu                = optional(number, null)       # falls back to var.master_mtu
    worker_nodes              = optional(number, 0)
    worker_node_cpus          = optional(number, 8)
    worker_node_cores_per_cpu = optional(number, 8)
    worker_node_memory        = optional(number, 8192)
    lb_ip_range               = string
    cni                       = string
    cni_options               = optional(string, "")
    load_balancer             = optional(string, "metallb")
    load_balancer_mode        = optional(string, "layer2")
    bgp_peer_address          = optional(string, "")
    bgp_peer_asn              = optional(string, "")
    cluster_build             = optional(string, "1")
    k8s_version               = optional(string, "latest")
    k8s_install_git_branch    = optional(string, "main")
    flux_install              = optional(bool, false)
    flux_git_path             = optional(string, null)
    flux_git_branch           = optional(string, "main")
    flux_git_repo             = optional(string, "GitOps")
    vmware_csi_install        = optional(bool, false)
    vmware_cpi_install        = optional(bool, false)
    vmware_cpi_region         = optional(string, null)       # falls back to var.vmware_cpi_region
    vmware_cpi_zone           = optional(string, null)       # falls back to var.vmware_cpi_zone
    vmware_host               = optional(string, null)       # falls back to var.esxi_hostname
    vmware_datastore          = optional(string, null)       # falls back to var.template_datastore
    vmware_network            = optional(string, null)       # falls back to var.vsphere_network
    dns_domains               = optional(list(string), null) # falls back to var.dns_wildcard_domains. Delete this line if you don't use Windows DNS.
    dns_add_clusterless       = optional(bool, false)        # Also create the records without the cluster name. Delete this line if you don't use Windows DNS.
    dns_add_bare              = optional(bool, false)        # Also create the records without the wildcard. Delete this line if you don't use Windows DNS.
    azure_arc_connected       = optional(bool, false)
    azure_arc_subscription_id = optional(string, null) # falls back to var.azure_arc_subscription_id
    azure_arc_resource_group  = optional(string, null) # falls back to var.azure_arc_resource_group
    azure_arc_location        = optional(string, null) # falls back to var.azure_arc_location
    azure_arc_keyvault_csi    = optional(bool, true)
    azure_arc_acr_registry    = optional(string, null) # falls back to var.azure_arc_acr_registry
  }))

  validation {
    condition     = length(distinct([for c in var.kubernetes_clusters : lower(c.name)])) == length(var.kubernetes_clusters)
    error_message = "Cluster names must be unique (case-insensitive)."
  }
}
