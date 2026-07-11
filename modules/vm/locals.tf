locals {
  ssh_username                    = "ben"
  ssh_key_file                    = "${path.module}/scripts/sshkey.pem"
  flux_sealed_secrets_backup_file = "${path.module}/backup/${lower(var.k8s_cluster_name)}/sealed-secrets.yaml"
}