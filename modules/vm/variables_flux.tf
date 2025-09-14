variable "flux_install" {
  type        = bool
  default     = false
  description = "Install and bootstrap Flux."
}

variable "flux_git_branch" {
  type        = string
  default     = "main"
  description = "Git branch."
}

variable "flux_git_org" {
  type        = string
  default     = ""
  description = "Git org/user."
}

variable "flux_git_repo" {
  type        = string
  default     = ""
  description = "Git repo name."
}

variable "flux_git_path" {
  type        = string
  default     = ""
  description = "Path in repo for cluster config."
}

variable "flux_git_https_username" {
  type        = string
  default     = ""
  description = "HTTPS username."
}

variable "flux_git_https_password" {
  type        = string
  default     = ""
  sensitive   = true
  description = "HTTPS password or PAT."
}
