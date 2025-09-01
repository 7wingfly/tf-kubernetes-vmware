variable "name" {
  type = string
}

variable "num_cpus" {
  type    = number
  default = 4
}

variable "num_cores_per_socket" {
  type    = number
  default = 4
}

variable "memory" {
  type    = number
  default = 6144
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
      thin_provisioned = false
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

variable "local_user" {
  type        = string
  description = "Username of existing user on VM template"
  default     = "ben"
  validation {
    condition     = length(trimspace(var.local_user)) > 0
    error_message = "local_user must be a non-empty string."
  }
}

variable "ssh_key_file" {
  type    = string
  default = "~/.ssh/template-ubuntu-24-04.pem"
}

variable "k8s_join_cmd_output_file" {
  type    = string
  default = "/tmp/kube_join_command.sh"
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

variable "k8s_lb_ip_range" {
  type    = string
  default = ""
}

variable "k8s_cni" {
  type    = string
  default = ""
}

# k8s worker variables

variable "k8s_master_ip" {
  type    = string
  default = ""
}

variable "k8s_token" {
  type      = string
  default   = ""
  sensitive = true
}

variable "k8s_cert_hash" {
  type      = string
  default   = ""
  sensitive = true
}
