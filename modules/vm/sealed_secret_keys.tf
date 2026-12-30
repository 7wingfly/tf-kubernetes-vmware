data "external" "flux_sealed_secrets_cert_crt" {
  count   = var.k8s_master_node ? 1 : 0
  program = ["pwsh", "${local.scripts_path}/Get-SealedSecretCerts.ps1"]
  query = {
    power_state = vsphere_virtual_machine.kubernetes_node.power_state
    ip_address  = vsphere_virtual_machine.kubernetes_node.default_ip_address
    username    = var.ssh_username
    keyfile     = var.ssh_key_file
    cert_ext    = "crt"
  }
  depends_on = [vsphere_virtual_machine.kubernetes_node]
}

resource "local_file" "flux_sealed_secrets_cert_crt" {
  count          = var.k8s_master_node && var.flux_install ? 1 : 0
  depends_on     = [vsphere_virtual_machine.kubernetes_node, local_sensitive_file.kube_config, data.external.flux_sealed_secrets_cert_crt]
  content_base64 = data.external.flux_sealed_secrets_cert_crt[0].result.content
  filename       = "${local.sealed_secrets_path}/${lower(var.k8s_cluster_name)}.crt"
}

resource "null_resource" "backup_flux_sealed_secrets_certs" {
  count      = var.k8s_master_node && var.flux_install ? 1 : 0
  depends_on = [vsphere_virtual_machine.kubernetes_node, local_sensitive_file.kube_config]
  triggers = {
    file        = local.flux_sealed_secrets_backup_file
    kube_config = local.kube_config_file
    vm_id       = vsphere_virtual_machine.kubernetes_node.id
  }
  provisioner "local-exec" {
    when        = destroy
    interpreter = ["pwsh", "-Command"]
    command     = <<-EOT
      [IO.Directory]::CreateDirectory((Split-Path "${self.triggers.file}")) | Out-Null
      $secrets = kubectl get secret -l sealedsecrets.bitnami.com/sealed-secrets-key=active -n flux-system -o yaml --kubeconfig ${self.triggers.kube_config} | Out-String
      if ($LASTEXITCODE -eq 0 -and $secrets -match "tls.key") {
        [IO.File]::WriteAllText("${self.triggers.file}", $secrets)
      }
    EOT
    on_failure  = continue
  }
}

resource "null_resource" "initial_backup_flux_sealed_secrets_certs" {
  count      = var.k8s_master_node && var.flux_install ? 1 : 0
  depends_on = [local_sensitive_file.kube_config]
  triggers = {
    cert = data.external.flux_sealed_secrets_cert_crt[0].result.content
  }
  provisioner "local-exec" {
    interpreter = ["pwsh", "-Command"]
    command     = <<-EOT
      if (Test-Path "${local.flux_sealed_secrets_backup_file}") { exit 0 }
      $secrets = kubectl get secret -l sealedsecrets.bitnami.com/sealed-secrets-key=active -n flux-system -o yaml --kubeconfig ${local.kube_config_file} | Out-String
      if ($LASTEXITCODE -eq 0 -and $secrets -match "tls.key") {
        [IO.Directory]::CreateDirectory((Split-Path "${local.flux_sealed_secrets_backup_file}")) | Out-Null
        [IO.File]::WriteAllText("${local.flux_sealed_secrets_backup_file}", $secrets)
      }
    EOT
    on_failure  = continue
  }
}

data "local_sensitive_file" "flux_sealed_secrets_cert_backup" {
  count    = fileexists(local.flux_sealed_secrets_backup_file) && var.k8s_master_node ? 1 : 0
  filename = local.flux_sealed_secrets_backup_file
}
