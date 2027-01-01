# Init and k8s script variables

variable "ssh_username" {
  type      = string
  sensitive = true
}

variable "ssh_key_file" {
  type      = string
  sensitive = true
}

variable "k8s_output_path" {
  type = string
}

variable "cluster_build" {
  type        = string
  description = "The cluster build version. Use this to trigger a rebuild of the cluster."
}

variable "k8s_version" {
  type    = string
  default = "latest"
  validation {
    condition     = can(regex("^(latest|Unknown|[0-9]{1,2}(\\.[0-9]{1,2}){1,2})$", var.k8s_version))
    error_message = "Kubernetes version must be 'latest', 'Unknown', or in the format 'X.Y.Z', e.g. '1.34.1'."
  }
}

variable "k8s_install_git_branch" {
  type    = string
  default = "main"
}

variable "k8s_master_node" {
  type    = bool
  default = false
}

# k8s master variables

variable "k8s_cluster_name" {
  type    = string
  default = ""
}

variable "k8s_load_balancer" {
  type    = string
  default = "metallb"
  validation {
    condition     = can(regex("^(cilium|metallb|none)$", var.k8s_load_balancer))
    error_message = "Supported load balancers are 'cilium', 'metallb', or 'none'."
  }
  validation {
    condition     = var.k8s_load_balancer != "cilium" || var.k8s_cni == "cilium"
    error_message = "Cilium load balancer requires Cilium CNI to be installed."
  }
}

variable "k8s_load_balancer_mode" {
  type    = string
  default = "layer2"
  validation {
    condition     = can(regex("^(layer2|bgp)$", var.k8s_load_balancer_mode))
    error_message = "Supported load balancer modes are 'layer2' or 'bgp'."
  }
}

variable "k8s_load_balancer_ip_range" {
  type    = string
  default = ""
}

variable "k8s_bgp_peer_address" {
  type    = string
  default = ""
  validation {
    condition     = var.k8s_load_balancer_mode != "bgp" || var.k8s_bgp_peer_address != ""
    error_message = "k8s_bgp_peer_address is required when k8s_load_balancer_mode is bgp."
  }
}

variable "k8s_bgp_peer_asn" {
  type    = string
  default = ""
  validation {
    condition     = var.k8s_load_balancer_mode != "bgp" || var.k8s_bgp_peer_asn != ""
    error_message = "k8s_bgp_peer_asn is required when k8s_load_balancer_mode is bgp."
  }
}

variable "k8s_cni" {
  type    = string
  default = "flannel"
  validation {
    condition     = can(regex("^(cilium|flannel)$", var.k8s_cni))
    error_message = "Supported CNI's are 'cilium' or 'flannel'."
  }
}

variable "k8s_cni_options" {
  type    = string
  default = ""
}

variable "k8s_allow_master_schedule" {
  type    = bool
  default = false
}

# k8s worker variables

variable "k8s_join_ip" {
  type    = string
  default = ""
}

variable "k8s_join_token" {
  type    = string
  default = ""
}

variable "k8s_join_cert_hash" {
  type    = string
  default = ""
}

# k8s VMware CSI & CPI variables

variable "k8s_vmware_csi_install" {
  type    = bool
  default = false
}

variable "k8s_vmware_cpi_install" {
  type    = bool
  default = false
  validation {
    condition     = var.k8s_vmware_csi_install == false && var.k8s_vmware_cpi_install == true ? false : true
    error_message = "VMware CPI requires VMware CSI to be installed also."
  }
}

variable "k8s_vmware_csi_cpi_vcenter_hostname" {
  type = string
}

variable "k8s_vmware_csi_cpi_vcenter_username" {
  type = string
}

variable "k8s_vmware_csi_cpi_vcenter_password" {
  type      = string
  sensitive = true
}

variable "k8s_vmware_cpi_region_tag_category" {
  type = string
}

variable "k8s_vmware_cpi_zone_tag_category" {
  type = string
}

variable "k8s_vmware_cpi_region_tag" {
  type = string
}

variable "k8s_vmware_cpi_zone_tag" {
  type = string
}

