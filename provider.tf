terraform {
  required_version = ">= 1.9"

  required_providers {
    vsphere = {
      source  = "hashicorp/vsphere"
      version = "~> 2.12"
    }
    windns = { # Delete this provider if you don't use Windows DNS.
      source  = "portofportland/windns"
      version = ">= 0.5.3"
    }
    external = {
      source  = "hashicorp/external"
      version = "~> 2.4"
    }
    local = {
      source  = "hashicorp/local"
      version = "~> 2.9"
    }
    null = {
      source  = "hashicorp/null"
      version = "~> 3.3"
    }
  }
}

provider "vsphere" {
  vsphere_server       = var.vsphere_server
  user                 = var.terraform_username
  password             = var.terraform_password
  allow_unverified_ssl = var.vsphere_allow_unverified_ssl
  api_timeout          = 10
}

# Depends on OpenSSH server on DC and client locally
# Also requires running Terraform from PowerShell Desktop (not pwsh)
# or run the following command in PowerShell Core:
# $env:PSModulePath = [Environment]::GetEnvironmentVariable('PSModulePath','Machine')

# Delete this provider if you don't use Windows DNS.

provider "windns" {
  username = var.terraform_username
  password = var.terraform_password
  server   = var.win_dns_server
  usessl   = true
}
