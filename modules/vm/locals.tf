locals {
  scripts_path                    = "${path.module}/scripts"
  kube_config_file                = "${var.k8s_output_path}/kube_config/${lower(var.k8s_cluster_name)}.conf"
  sealed_secrets_path             = "${var.k8s_output_path}/sealed_secrets"
  flux_sealed_secrets_backup_file = "${var.k8s_output_path}/backup/${lower(var.k8s_cluster_name)}/sealed-secrets.yaml"
  azure_arc_resource_name         = "vmware-${lower(var.k8s_cluster_name)}-k8s"
}