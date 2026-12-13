terraform {
  # Remove if you don't use Windows DNS.
  required_providers {
    windns = {
      source  = "portofportland/windns"
      version = ">= 0.5.3"
    }
  }
}
