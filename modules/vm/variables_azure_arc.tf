variable "azure_arc_connected" {
  type        = bool
  default     = false
  description = "Connect the cluster to Azure Arc."
}

variable "azure_arc_tenant_id" {
  type        = string
  default     = ""
  description = "Azure Arc tenant ID."
}

variable "azure_arc_client_id" {
  type        = string
  default     = ""
  description = "Azure Arc client ID."
}

variable "azure_arc_client_secret" {
  type        = string
  default     = ""
  description = "Azure Arc client secret."
  sensitive   = true
}

variable "azure_arc_subscription_id" {
  type        = string
  default     = ""
  description = "Azure Arc subscription ID."
}

variable "azure_arc_resource_group" {
  type        = string
  default     = ""
  description = "Azure Arc resource group."
}

variable "azure_arc_location" {
  type        = string
  default     = "uksouth"
  description = "Azure Arc location."
}

variable "azure_arc_keyvault_csi" {
  type        = bool
  default     = false
  description = "Install Azure Key Vault CSI driver."
}

variable "azure_arc_acr_registry" {
  type        = string
  default     = ""
  description = "Azure Container Registry that worker nodes can pull images from using workload identity, e.g. myregistry.azurecr.io."
}
