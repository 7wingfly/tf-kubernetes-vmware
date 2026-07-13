locals {
  flux_sealed_secrets_backup_file = "${path.module}/backup/${lower(var.k8s_cluster_name)}/sealed-secrets.yaml"
}