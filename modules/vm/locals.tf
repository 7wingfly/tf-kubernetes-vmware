locals {
  scripts_path = "${path.module}/scripts"
  kube_config_file = "${path.module}/kube_config/${lower(var.k8s_cluster_name)}.conf"
  sealed_secrets_path = "${path.module}/sealed_secrets"
  flux_sealed_secrets_backup_file = "${path.module}/../../backup/${lower(var.k8s_cluster_name)}/sealed-secrets.yaml"
}