terraform {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
    windns = {
      source  = "nrkno/windns"
      version = "1.0.5"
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
provider "windns" {
  ssh_username = var.terraform_username
  ssh_password = var.terraform_password
  ssh_hostname = var.win_dns_server
  dns_server   = var.win_dns_server
}