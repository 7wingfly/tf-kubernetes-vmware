# Init and k8s script variables

variable "script_version" {
  type = string
}

variable "k8s_version" {
  type    = string
  default = "latest"
  validation {
    condition     = can(regex("^(latest|[0-9]{1,2}(\\.[0-9]{1,2}){1,2})$", var.k8s_version))
    error_message = "Kubernetes version must be 'latest' or in the format 'X.Y.Z', e.g. '1.34.1'."
  }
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
