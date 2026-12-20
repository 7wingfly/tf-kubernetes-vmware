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
  type        = string
  default     = "24"  
}

variable "ip_gateway" {
  type        = string
  default     = ""  
}

variable "dns_servers" {
  type        = list(string)
  default     = []
}

variable "mtu" {
  type        = number
  default     = null
}