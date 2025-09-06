variable "name" {
  type = string
  validation {
    condition     = length(var.name) >= 3
    error_message = "Name must be at least 3 characters long"
  }
}

variable "num_cpus" {
  type        = number
  default     = 4
  description = "Total vCPUs presented to the guest (sockets x cores)."
  validation {
    condition     = var.num_cpus >= 2 && var.num_cpus == floor(var.num_cpus)
    error_message = "num_cpus must be an integer ≥ 2 (total vCPUs)."
  }
}

variable "num_cores_per_socket" {
  type        = number
  default     = 4
  description = "Cores per virtual socket. sockets = num_cpus / num_cores_per_socket. Example: num_cpus=4 and num_cores_per_socket=2 → 2 sockets x 2 cores."
  validation {
    condition     = var.num_cores_per_socket >= 1 && var.num_cores_per_socket == floor(var.num_cores_per_socket) && var.num_cpus % var.num_cores_per_socket == 0
    error_message = "num_cores_per_socket must be an integer ≥ 1 and a clean factor of num_cpus."
  }
}

variable "memory" {
  type    = number
  default = 6144
  validation {
    condition     = var.memory >= 1700
    error_message = "Kubernetes requires at least 1700MB of RAM."
  }
}

variable "disks" {
  type = list(object({
    size             = number
    thin_provisioned = optional(bool, false)
    disk_mode        = optional(string, "persistent")
  }))
  default = [
    {
      size             = 128
      disk_mode        = "persistent"
      thin_provisioned = true
    }
  ]
}

variable "datastore_id" {
  type = string
}

variable "resource_pool_id" {
  type = string
}

variable "host_system_id" {
  type = string
}

variable "network_id" {
  type = string
}

variable "tags" {
  type    = list(string)
  default = []
}

variable "firmware" {
  type    = string
  default = "efi"
}

variable "template_uuid" {
  type    = string
  default = null
}

variable "domain" {
  type = string
}

# Init and k8s script variables

variable "script_version" {
  type = string
}

variable "script_text" {
  type    = string
  default = null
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

variable "k8s_lb_ip_range" {
  type    = string
  default = ""
}

variable "k8s_cni" {
  type    = string
  default = "flannel"
  validation {
    condition     = can(regex("^(cilium|flannel)$", var.k8s_cni))
    error_message = "Supported CNI's are 'cilium' or 'flannel'."
  }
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
