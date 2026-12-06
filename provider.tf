terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
    windns = {
      source  = "portofportland/windns"
      version = ">= 0.5.3"
    }
  }
}

provider "azurerm" {
  features {}
}

provider "vsphere" {
  vsphere_server       = var.vsphere_server
  user                 = var.terraform_username
  password             = var.terraform_password
  allow_unverified_ssl = true
  api_timeout          = 10
}

# Depends on OpenSSH server on DC and client locally
# Also requires running Terraform from PowerShell Desktop (not pwsh)
# or run the following command in PowerShell Core:
# $env:PSModulePath = [Environment]::GetEnvironmentVariable('PSModulePath','Machine')
provider "windns" {
  username = var.terraform_username
  password = var.terraform_password
  server   = var.win_dns_server
  usessl   = true
}