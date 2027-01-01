# tf-kubernetes-vmware

## Overview

This Terraform project creates Virtual Machines in a VMware vCenter environment, then uses [AutoK8s](https://github.com/7wingfly/autok8s) to install a Kubernetes cluster on them. Optionally, the Kubernetes cluster can be joined to Azure via Azure Arc (requires an Azure subscription and a service principal with the correct roles).

Any number of clusters can be defined in a single list variable, so adding, scaling, rebuilding or removing a cluster is a matter of editing `terraform.tfvars` and running `terraform apply`.

I built this project for my personal home lab and have made it public as it may be useful for others building K8s clusters in VMware. It's designed around my setup, so you may have to adapt parts of it to suit your own.

## Features

**Clusters and nodes**
- Multiple clusters from one `kubernetes_clusters` list, each with its own vApp, VM folder and vSphere tags.
- One master node plus any number of worker nodes. Workers join the cluster automatically and install the same Kubernetes version as the master.
- Scale workers up or down by changing `worker_nodes`. Removed workers are cordoned, drained and deleted from the cluster before their VM is destroyed.
- Single-node clusters: with no workers, the master is made schedulable.
- Kubernetes version pinning (`1.33`, `1.33.2`) or `latest`.
- Per-cluster CPU, cores-per-socket and memory sizing for master and worker nodes.
- Optional vApp and VM CPU/memory reservations, with CPU reserved as a configurable percentage of the nominal clock speed.
- Rebuild a cluster from scratch by bumping `cluster_build`.
- Nested hardware virtualization is enabled on all nodes.

**Networking**
- Per-cluster port group, so clusters can be placed on different networks or VLANs.
- CNI: Flannel or Cilium, with custom Cilium Helm options.
- `LoadBalancer` services via MetalLB, Cilium LB IPAM or none, using an IP range per cluster. You can also choose between `layer2` (default) and `bgp` modes.
- Static IP (plus optional additional IPs) on the master. Gateway and DNS servers are taken from DHCP unless set explicitly, and MTU (e.g. jumbo frames) is configurable globally or per cluster.
- Windows DNS A records for every node, plus optional wildcard records such as `*.<cluster>.<domain>` pointing at the cluster's first load balancer IP.

**Storage**
- A second disk on the master node, mounted at `/mnt/disk2`, backs NFS (the default `StorageClass`) and SMB persistent volume shares.
- Optional vSphere CSI driver for vSphere-backed persistent volumes.
- Optional vSphere CPI, with `k8s-region` / `k8s-zone` tags created and assigned by Terraform so that nodes get topology labels.

**GitOps and secrets**
- Optional Flux bootstrap into a GitHub repository, with a per-cluster path.
- Sealed Secrets: the public cert is exported locally for `kubeseal`, and the private key is backed up and then restored on rebuild, so existing `SealedSecret`s keep working.

**Azure Arc**
- Optional Arc onboarding with the OIDC issuer and workload identity, `cluster-connect`, `azure-rbac` and the Key Vault Secrets Provider extension.
- Optional image pulls from Azure Container Registry using workload identity, meaning no `imagePullSecrets` are needed.
- The Arc resource is removed from Azure when the cluster is destroyed.

**Local outputs**
- A kubeconfig per cluster in `./cluster_files/kube_config/<cluster>.conf`.
- Master/worker IPs and installed Kubernetes versions as Terraform outputs.

## Prerequisites

In order to use this project you will need the following:

- A physical or virtual machine running ESXi 7.0 U3 or later.
- VMware vCenter 7.0 U3 or later (for full CSI/CNS feature coverage, keep vCenter and all ESXi hosts on the same major/minor version).
- A Virtual Machine template with Ubuntu installed that VMs will be cloned from. This VM must have the following configuration:
  - VMware hardware version 15 or above
  - A SCSI controller of type VMware Paravirtual
  - A network card of type VMXNET3
  - VMware Tools installed
  - SSH enabled with your public key authorized in `/home/<user>/.ssh/authorized_keys`.
- A DHCP server on each network (port group) that clusters are connected to. Worker nodes use DHCP, and master nodes use it at first boot before switching to their static IP.
- A Windows DNS server with SSH enabled (optional). 
- A router that supports BGP (optional, only required if you want to use the `bgp` load balancer mode). See the BGP [example](./EXAMPLES.md#bgp-load-balancer) for details.

> [!TIP] 
> If you don't use Windows DNS, remove the following. Each one is marked with a comment, so you can find them all by searching the project for `don't use Windows DNS`:
>  - The file `./modules/vm/resource_dns.tf`
>  - The `windns` provider from `./provider.tf` (two places) and `./modules/vm/provider.tf`
>  - The `windns` resource in `./resource_clusters.tf`
>  - The `win_dns_server` and `dns_wildcard_domains` variables, and the `dns_domains`, `dns_add_clusterless` and `dns_add_bare` cluster attributes, in `./variables.tf`
>  - The `dns_domains`, `dns_add_clusterless` and `dns_add_bare` lines and the `domain_entries` and `app_domains` blocks in `./locals.tf`
>  - The Windows DNS settings in your `terraform.tfvars`

For more info on creating and configuring the VM template, see [vm_template_ubuntu.md](./vm_template_ubuntu.md).

You will need the following tools installed on your local machine:

- Terraform v1.9 or higher.
- PowerShell Core 7 or above
- SSH client
- kubectl
- kubeseal (optional)
- flux CLI (optional)

You will also need to provide the following in local config:

- Hostname of vCenter
- Name of ESXi host and Datastore to create VMs on.
- Name of your VM template, as it appears in vCenter (`vm_template_name`)
- vCenter credentials used by Terraform for the creation / destruction of VMs and other resources.
- vCenter credentials to pass into the Kubernetes CPI/CSI drivers for use within the cluster.
- A private key that can be used for SSH into the VMs

Optionally if you want to use Flux you will need to provide:

- The name of a GitHub repo to bootstrap Flux into
- The username for the GitHub repo
- A PAT token associated with the GitHub user

If you want to connect to Azure Arc you will need:

- Azure tenant and subscription IDs
- Resource group name
- Client ID and secret of a service principal with the following RBAC roles:
  - `Kubernetes Cluster - Azure Arc Onboarding`
  - `Azure Kubernetes Service Arc Contributor Role` (required for clean up)

## Getting started

1. Build the VM template as described in [vm_template_ubuntu.md](./vm_template_ubuntu.md). You can call it anything; set `vm_template_name` to its name in the next step.
2. Copy the example config files and fill them in:
   ```powershell
   Copy-Item terraform.tfvars.example terraform.tfvars
   Copy-Item secrets.auto.tfvars.example secrets.auto.tfvars
   ```
   Both copies are git-ignored.
3. Define your clusters in `kubernetes_clusters`. See [EXAMPLES.md](./EXAMPLES.md) for every option with worked examples.
4. Run Terraform from PowerShell:
   ```powershell
   terraform init
   terraform apply
   ```
   If you use Windows DNS and run Terraform from PowerShell 7 (`pwsh`), run this first in the same session. The `windns` provider needs the Windows PowerShell module path:
   ```powershell
   $env:PSModulePath = [Environment]::GetEnvironmentVariable('PSModulePath','Machine')
   ```
5. Use the generated kubeconfig:
   ```powershell
   kubectl get nodes --kubeconfig ./cluster_files/kube_config/<cluster>.conf
   ```

### What to expect after `terraform apply`

- **The cluster will still be building when Terraform finishes.** Terraform only waits until the master is far enough along to provide the kubeconfig and join command. Worker nodes, Flux, the vSphere drivers and Azure Arc may take several more minutes. To follow the progress, run `tail -f /var/log/k8s_vm_init.log` on a node, or watch the nodes become `Ready` with `kubectl get nodes -w`.
- **If you use Flux and Sealed Secrets, run `terraform apply` a second time.** Sealed Secrets isn't installed yet during the first run, so its public cert can't be extracted and its private key can't be backed up. Until then, `./cluster_files/sealed_secrets/<cluster>.crt` contains an "Unavailable" message instead of a cert. Once the Sealed Secrets controller is running, apply again to fetch the cert and back up the key.
- **Terraform will occasionally report additional IPs on the nodes.** Once the CNI is running, VMware Tools also reports its internal addresses (e.g. `10.244.x.x`), so a plan may show that `guest_ip_addresses` has changed outside of Terraform. This is expected and doesn't change the VMs.

### State

No backend is configured, so state is stored locally in `terraform.tfstate` (git-ignored). The state contains secrets. To use a remote backend without committing it, create a `backend_override.tf` (git-ignored by the `*_override.tf` rule), for example:

```hcl
terraform {
  backend "azurerm" {
    resource_group_name  = "my-rg"
    storage_account_name = "mystorageaccount"
    container_name       = "tfstate"
    key                  = "vmware.tfstate"
    use_azuread_auth     = true
  }
}
```

## Creation

VMs are created via the `vm` module in `./modules/vm`. The VM is cloned from the template, and VMware guest customization runs [`vm_init.sh`](./modules/vm/scripts/vm_init.sh). That script partitions and mounts the master's data disk, configures static networking, disables IPv6 and unattended-upgrades, and then runs the AutoK8s install script for the node's role. The log is written to `/var/log/k8s_vm_init.log` on each node.

Several PowerShell scripts in `./modules/vm/scripts` connect to the master over SSH to extract:
- the kubeconfig for local use
- the `kubeadm join` command for worker nodes to join the cluster
- the Sealed Secrets public cert, for local use with the kubeseal CLI. See: https://kubeseal.com/

These files are written to `./cluster_files`.

After the main AutoK8s scripts have run, the VMware AutoK8s [scripts](https://github.com/7wingfly/autok8s/tree/main/vmware) are then executed, which install the vSphere CPI and CSI drivers. This project uses Terraform to create and assign tags for `k8s-region` and `k8s-zone`, which are used by the CPI driver to add labels to nodes.

If you have opted to connect to Azure Arc, on the master node the init script will run `az connectedk8s connect` with options to enable workload identity and the OIDC issuer, install the features `cluster-connect` and `azure-rbac`, and install the Key Vault secrets provider extension. Finally, it will append the Azure Arc OIDC issuer URL to the kube-apiserver manifest to enable workload identity.

If `azure_arc_acr_registry` is also set, the init script will install the [ACR credential provider](https://github.com/kubernetes-sigs/cloud-provider-azure) on the worker nodes and configure the kubelet to use it, so that images can be pulled from Azure Container Registry using workload identity. This needs some additional config in Azure and in the cluster. See the [example](./EXAMPLES.md#pulling-images-from-azure-container-registry) for details.

Changes to `vm_init.sh` do not affect existing VMs. Bump a cluster's `cluster_build` to rebuild it with the current script.

### Destruction

The `secret` containing the Sealed Secrets private key is stored in `./cluster_files/backup/<cluster_name>/sealed-secrets.yaml` once Sealed Secrets is running, and is updated upon destruction of the cluster. If the cluster is rebuilt or recreated, this `secret` is restored and replaces the one generated by the Sealed Secrets Helm chart. This means that previous `SealedSecret`s can still be decrypted after a cluster rebuild.

All PodDisruptionBudgets are deleted before the nodes are destroyed, so that draining is not blocked.

Additionally, when a worker node is destroyed, a script is run which cordons and drains the node and then deletes it from the cluster. The script exists within a `null_resource` called `drain_node`, which can be found in [`./modules/vm/resource_cleanup.tf`](./modules/vm/resource_cleanup.tf).

The Azure Arc resource will also be deleted when a whole cluster is destroyed.

---
### Post-install steps

Useful commands post install:

Install NGINX Gateway: 
```
helm install ngf oci://ghcr.io/nginx/charts/nginx-gateway-fabric --namespace nginx-gateway --create-namespace --version 2.4.0 --wait
```
