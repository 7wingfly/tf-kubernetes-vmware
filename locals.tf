locals {
  workers = flatten([
    for c in var.kubernetes_clusters : [
      for i in range(c.nodes) : {
        key                    = "${c.name}-${i + 1}"
        cluster                = c.name
        vm_name                = "SRV-K8S-${upper(c.name)}-NODE${format("%02s", i + 1)}"
        script_version         = c.script_version
        k8s_install_git_branch = c.k8s_install_git_branch
      }
    ]
  ])

  template_map = {}
}