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

variable "cpu_reservation" {
  type        = number
  default     = 0
  description = "Amount of CPU (MHz) guaranteed available to this VM. 0 means no reservation."
}

variable "memory_reservation" {
  type        = number
  default     = 0
  description = "Amount of memory (MB) guaranteed available to this VM. 0 means no reservation."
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

variable "primary_ip_address" {
  type    = string
  default = ""
  validation {
    condition     = var.primary_ip_address == "" || can(regex("^([0-9]{1,3}\\.){3}[0-9]{1,3}$", var.primary_ip_address))
    error_message = "primary_ip_address must be a valid IPv4 address or null."
  }
  validation {
    condition     = var.k8s_master_node == false || var.primary_ip_address != ""
    error_message = "primary_ip_address must be provided for master nodes."
  }
}

variable "additional_ip_addresses" {
  type    = list(string)
  default = []
}

variable "ip_cidr" {
  type    = string
  default = "24"
}