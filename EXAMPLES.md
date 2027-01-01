# Cluster configuration examples

Clusters are defined as a list in the `kubernetes_clusters` variable, normally in `terraform.tfvars` (copy [`terraform.tfvars.example`](./terraform.tfvars.example) to get started). Each entry builds one cluster: a vApp and VM folder in vCenter, one master node and zero or more worker nodes.

Only `name`, `master_ip`, `lb_ip_range` and `cni` are required. Everything else has a default, and several attributes fall back to a top-level variable when left unset (see the [reference](#attribute-reference) at the bottom).

- [Minimal single-node cluster](#minimal-single-node-cluster)
- [Master with worker nodes](#master-with-worker-nodes)
- [Cilium CNI and load balancer](#cilium-cni-and-load-balancer)
- [BGP load balancer](#bgp-load-balancer)
- [Pinning the Kubernetes version](#pinning-the-kubernetes-version)
- [Node sizing](#node-sizing)
- [Static networking](#static-networking)
- [vSphere CSI and CPI drivers](#vsphere-csi-and-cpi-drivers)
- [Placement on a specific host, datastore and network](#placement-on-a-specific-host-datastore-and-network)
- [Wildcard DNS records](#wildcard-dns-records)
- [Flux GitOps](#flux-gitops)
- [Resource reservations](#resource-reservations)
- [Azure Arc](#azure-arc)
- [Pulling images from Azure Container Registry](#pulling-images-from-azure-container-registry)
- [Kitchen sink](#kitchen-sink)
- [Rebuilding a cluster](#rebuilding-a-cluster)
- [Attribute reference](#attribute-reference)

---

## Minimal single-node cluster

A single master node with no workers. When `worker_nodes` is `0` the master taint is removed, so workloads can be scheduled on it. MetalLB is the default load balancer.

```hcl
kubernetes_clusters = [
  {
    name        = "dev"
    master_ip   = "192.168.0.50"
    lb_ip_range = "192.168.0.60-192.168.0.69"
    cni         = "flannel"
  }
]
```

This creates the VM `SRV-K8S-DEV-MASTER` in the vApp `Kubernetes - dev`.

## Master with worker nodes

Workers are named `SRV-K8S-<NAME>-NODE01`, `-NODE02` and so on, and join the cluster automatically. Worker nodes get their address from DHCP. Only the master needs a static IP.

```hcl
  {
    name         = "prod"
    master_ip    = "192.168.0.70"
    lb_ip_range  = "192.168.0.80-192.168.0.89"
    cni          = "flannel"
    worker_nodes = 3
  }
```

Changing `worker_nodes` scales the cluster. When a worker is removed it is cordoned, drained and deleted from the cluster before the VM is destroyed.

## Cilium CNI and load balancer

`load_balancer` can be `metallb` (default), `cilium` or `none`. The Cilium load balancer requires `cni = "cilium"`. `cni_options` are passed straight to the Cilium Helm install.

```hcl
  {
    name          = "cilium"
    master_ip     = "192.168.0.90"
    lb_ip_range   = "192.168.0.100-192.168.0.109"
    cni           = "cilium"
    load_balancer = "cilium"
    cni_options   = "--set egressGateway.enabled=true --set bpf.masquerade=true"
    worker_nodes  = 2
  }
```

## BGP load balancer

By default load balancer IPs are announced in `layer2` mode, which means `lb_ip_range` has to be in the same subnet as the nodes. If you have a router that supports BGP you can set `load_balancer_mode` to `bgp` instead. The nodes will then peer with your router and advertise each load balancer IP as a route, so `lb_ip_range` can be in a completely separate subnet. This works with both `metallb` and `cilium`.

```hcl
  {
    name               = "bgp"
    master_ip          = "192.168.0.30"
    lb_ip_range        = "192.168.10.10-192.168.10.19"
    cni                = "cilium"
    load_balancer      = "cilium"
    load_balancer_mode = "bgp"
    bgp_peer_address   = "192.168.0.1" # your router
    bgp_peer_asn       = "65000"       # your router's AS number
    worker_nodes       = 2
  }
```

You will also need to configure BGP on your router. The nodes use the AS number `65010`, which is the default in AutoK8s, so your router must be set up to accept peers with that number. Here's an example config for routers that use FRR, such as UniFi gateways:

```
router bgp 65000
 bgp router-id 192.168.0.1
 neighbor K8S peer-group
 neighbor K8S remote-as 65010
 bgp listen range 192.168.0.0/24 peer-group K8S
 !
 address-family ipv4 unicast
  neighbor K8S activate
  neighbor K8S soft-reconfiguration inbound
  neighbor K8S route-map K8S-IN in
  neighbor K8S route-map K8S-OUT out
  maximum-paths 8
 exit-address-family
!
ip prefix-list K8S-LB seq 10 permit 192.168.10.0/24 ge 32
!
route-map K8S-IN permit 10
 match ip address prefix-list K8S-LB
!
route-map K8S-OUT deny 10
```

The `bgp listen range` is the subnet your nodes are in. Any node in that subnet can peer with the router, meaning you don't need to change the config when you add or rebuild nodes. The `prefix-list` is the subnet your load balancer IPs are in, and the router will ignore any routes outside of it.

> [!IMPORTANT]
>
> - Multiple clusters can peer with the same router, but each one must have its own `lb_ip_range`.
> - You do not need to create a network or VLAN on your router for the load balancer IPs.
> - With `metallb`, only the worker nodes will announce load balancer IPs. If the cluster has no worker nodes then the master node will announce them instead.

## Pinning the Kubernetes version

`k8s_version` defaults to `latest`. Set it to a minor (`1.33`) or patch (`1.33.2`) version to pin it. Workers always install the version reported by the master.

`k8s_install_git_branch` selects the [AutoK8s](https://github.com/7wingfly/autok8s) branch the install scripts are fetched from. This is useful for testing changes to AutoK8s.

```hcl
  {
    name                   = "pinned"
    master_ip              = "192.168.0.110"
    lb_ip_range            = "192.168.0.120-192.168.0.129"
    cni                    = "flannel"
    k8s_version            = "1.33"
    k8s_install_git_branch = "main"
  }
```

## Node sizing

`*_cpus` is the total vCPU count. `*_cores_per_cpu` is cores per socket and must divide evenly into it, e.g. 8 vCPUs with 4 cores per socket gives 2 sockets. Memory is in MB.

```hcl
  {
    name                      = "big"
    master_ip                 = "192.168.0.130"
    lb_ip_range               = "192.168.0.140-192.168.0.149"
    cni                       = "cilium"
    master_node_cpus          = 4
    master_node_cores_per_cpu = 4
    master_node_memory        = 8192
    worker_nodes              = 4
    worker_node_cpus          = 16
    worker_node_cores_per_cpu = 8
    worker_node_memory        = 32768
  }
```

## Static networking

The master node is given a static IP. By default the gateway and DNS servers are taken from whatever DHCP handed out when the VM first booted, so normally nothing else is needed.

To set them explicitly for every cluster, use the top-level variables:

```hcl
master_ip_cidr     = "24"
master_gateway     = "192.168.0.1"
master_dns_servers = ["192.168.0.10", "192.168.0.11"]
master_mtu         = 9000 # jumbo frames; omit to leave the interface default
```

Or override them per cluster, e.g. for a cluster on a different subnet or VLAN. Set `vmware_network` to the port group for that network; it defaults to the top-level `vsphere_network`. `master_additional_ips` adds extra addresses to the master's NIC, which is handy if you want a separate IP for an API server VIP or ingress.

```hcl
  {
    name                  = "lab"
    vmware_network        = "Lab VLAN"
    master_ip             = "10.10.0.20"
    master_additional_ips = ["10.10.0.21"]
    master_ip_cidr        = "16"
    master_gateway        = "10.10.0.1"
    master_dns_servers    = ["10.10.0.2"]
    master_mtu            = 1500
    lb_ip_range           = "10.10.0.200-10.10.0.220"
    cni                   = "flannel"
  }
```

If you set `master_gateway` at the top level, you must override it for any cluster on a different subnet. Otherwise the master can't reach its gateway, so it has no route out of its subnet and the Kubernetes install fails. The network also needs a DHCP server for the worker nodes.

## vSphere CSI and CPI drivers

`vmware_csi_install` installs the vSphere CSI driver, giving you a vSphere-backed `StorageClass` for persistent volumes. `vmware_cpi_install` installs the vSphere Cloud Provider, which needs the CSI driver as well. The drivers authenticate with `kube_username` / `kube_password`.

The CPI labels nodes with `topology.kubernetes.io/region` and `zone`, using the `k8s-region` and `k8s-zone` vSphere tags that Terraform creates and assigns. They default to the top-level `vmware_cpi_region` / `vmware_cpi_zone` and can be set per cluster:

```hcl
  {
    name               = "storage"
    master_ip          = "192.168.0.150"
    lb_ip_range        = "192.168.0.160-192.168.0.169"
    cni                = "cilium"
    worker_nodes       = 2
    vmware_csi_install = true
    vmware_cpi_install = true
    vmware_cpi_region  = "london"
    vmware_cpi_zone    = "rack-a"
  }
```

## Placement on a specific host, datastore and network

By default VMs are placed on `esxi_hostname` / `template_datastore` and connected to the `vsphere_network` port group. Override per cluster to spread clusters across hosts or networks. The port group must exist on the cluster's host. If it's on a different subnet, see [Static networking](#static-networking) too.

```hcl
  {
    name             = "esx2"
    master_ip        = "192.168.0.170"
    lb_ip_range      = "192.168.0.180-192.168.0.189"
    cni              = "flannel"
    vmware_host      = "esxi02.example.com"
    vmware_datastore = "esxi02-ssd"
    vmware_network   = "VM Network"
  }
```

## Wildcard DNS records

For every domain in `dns_domains`, a wildcard record containing the cluster name is created on the Windows DNS server, such as `*.apps.example.com`. It points at the first IP in `lb_ip_range`, so give your ingress or gateway that address and every hostname under the cluster resolves to it. The default comes from the top-level `dns_wildcard_domains` (empty = no records).

```hcl
  {
    name        = "apps"
    master_ip   = "192.168.0.190"
    lb_ip_range = "192.168.0.200-192.168.0.209" # *.apps.example.com -> 192.168.0.200
    cni         = "cilium"
    dns_domains = ["example.com"]
  }
```

You can also use sub domains, and add records without the cluster name or the wildcard:

```hcl
  {
    name                = "apps"
    master_ip           = "192.168.0.190"
    lb_ip_range         = "192.168.0.200-192.168.0.209"
    cni                 = "cilium"
    dns_domains         = ["example.com", "api.example.com"]
    dns_add_clusterless = true
    dns_add_bare        = true
  }
```

This creates the following records, all pointing at `192.168.0.200`:

| Created by | `example.com` | `api.example.com` |
|---|---|---|
| `dns_domains` | `*.apps.example.com` | `*.api.apps.example.com` |
| `dns_add_clusterless` | `*.example.com` | `*.api.example.com` |
| `dns_add_bare` | `apps.example.com` | `api.apps.example.com` |
| Both `dns_add_` settings | `example.com` | `api.example.com` |

Only one cluster can use `dns_add_clusterless` for each domain, as the records would be the same for every cluster. The zone is the last two parts of the domain (`example.com`) and must already exist on the DNS server. If it already has any of these records, delete them first, otherwise the name will resolve to both addresses.

Every node also gets an A record in `dns_domain`.

## Flux GitOps

With `flux_install = true`, Flux is bootstrapped into a GitHub repo owned by `flux_git_https_username`, authenticating with the PAT in `flux_git_https_password`. Sealed Secrets is also installed, and its public cert is written to `./cluster_files/sealed_secrets/<cluster>.crt` for use with `kubeseal`.

`flux_git_path` defaults to `clusters/<name>`.

```hcl
  {
    name            = "gitops"
    master_ip       = "192.168.0.210"
    lb_ip_range     = "192.168.0.220-192.168.0.229"
    cni             = "cilium"
    load_balancer   = "cilium"
    worker_nodes    = 2
    flux_install    = true
    flux_git_repo   = "GitOps"
    flux_git_branch = "main"
    flux_git_path   = "clusters/gitops"
  }
```

The Sealed Secrets private key is backed up to `./cluster_files/backup/<cluster>/sealed-secrets.yaml` and restored when the cluster is rebuilt. Existing `SealedSecret`s in the repo therefore keep working.

## Resource reservations

`resource_reservation = true` reserves memory and CPU on the vApp and on each VM, so the cluster keeps its share on an overcommitted host. Memory is reserved in full. CPU is reserved at `vCPUs x cpu_mhz_per_vcpu x cpu_reservation_percent / 100` (top-level defaults: 2000 MHz and 50%).

```hcl
  {
    name                 = "reserved"
    master_ip            = "192.168.0.230"
    lb_ip_range          = "192.168.0.240-192.168.0.249"
    cni                  = "flannel"
    worker_nodes         = 2
    resource_reservation = true
    cpu_mhz_per_vcpu     = 2400 # match your host's clock speed
  }
```

## Azure Arc

`azure_arc_connected = true` connects the cluster to Azure Arc with workload identity and the OIDC issuer enabled, plus the `cluster-connect` and `azure-rbac` features. The Key Vault Secrets Provider extension is installed too, unless `azure_arc_keyvault_csi = false`.

Credentials come from `azure_arc_tenant_id`, `azure_arc_client_id` and `azure_arc_client_secret`. Subscription, resource group and location default to the top-level `azure_arc_*` variables and can be overridden per cluster:

```hcl
  {
    name                      = "arc"
    master_ip                 = "192.168.0.11"
    lb_ip_range               = "192.168.0.12-192.168.0.19"
    cni                       = "cilium"
    worker_nodes              = 1
    azure_arc_connected       = true
    azure_arc_subscription_id = "00000000-0000-0000-0000-000000000000"
    azure_arc_resource_group  = "rg-arc-clusters"
    azure_arc_location        = "westeurope"
    azure_arc_keyvault_csi    = true
  }
```

The Arc resource is named `vmware-<cluster>-k8s` and is deleted when the cluster is destroyed.

## Pulling images from Azure Container Registry

Set `azure_arc_acr_registry` to let pods pull images from an Azure Container Registry using workload identity, so you don't have to create `imagePullSecrets`. Each app pulls its images with its own managed identity. The cluster must be connected to Azure Arc and have at least one worker node, as the credential provider is only installed on workers.

```hcl
  {
    name                   = "acr"
    master_ip              = "192.168.0.31"
    lb_ip_range            = "192.168.0.32-192.168.0.39"
    cni                    = "cilium"
    worker_nodes           = 2
    azure_arc_connected    = true
    azure_arc_acr_registry = "myregistry.azurecr.io"
  }
```

You can also set `azure_arc_acr_registry` as a top-level variable to use the same registry for every Arc-connected cluster. Set it to `""` on a cluster to opt out.

This project only configures the nodes. You will also need the following in Azure and in the cluster. The examples are for an app called `my-app`, which has a namespace and service account of the same name.

### Azure

Each app needs a managed identity with the `AcrPull` role on the registry, and a federated credential that trusts the app's service account. Here's an example in Terraform:

```hcl
data "azapi_resource" "arc_cluster" {
  type                   = "Microsoft.Kubernetes/connectedClusters@2026-05-01"
  name                   = "vmware-acr-k8s"
  parent_id              = azurerm_resource_group.example.id
  response_export_values = ["properties.oidcIssuerProfile.issuerUrl"]
}

resource "azurerm_user_assigned_identity" "my_app" {
  name                = "my-app"
  resource_group_name = azurerm_resource_group.example.name
  location            = azurerm_resource_group.example.location
}

resource "azurerm_federated_identity_credential" "my_app" {
  name                = "my-app"
  resource_group_name = azurerm_resource_group.example.name
  parent_id           = azurerm_user_assigned_identity.my_app.id
  audience            = ["api://AzureADTokenExchange"]
  issuer              = data.azapi_resource.arc_cluster.output.properties.oidcIssuerProfile.issuerUrl
  subject             = "system:serviceaccount:my-app:my-app" # system:serviceaccount:<namespace>:<service account>
}

resource "azurerm_role_assignment" "my_app_acr_pull" {
  scope                = azurerm_container_registry.example.id
  role_definition_name = "AcrPull"
  principal_id         = azurerm_user_assigned_identity.my_app.principal_id
  principal_type       = "ServicePrincipal"
}

output "my_app_client_id" {
  value = azurerm_user_assigned_identity.my_app.client_id
}
```

The cluster must have finished connecting to Azure Arc before you apply this. The issuer URL changes when a cluster is rebuilt, so you will need to apply it again after a rebuild.

### Cluster permissions

Nodes aren't allowed to request the service account tokens by default. Add the following to each cluster.

```yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: kubelet-acr-token-audience
rules:
  - apiGroups: [""]
    resources: ["api://AzureADTokenExchange"]
    verbs: ["request-serviceaccounts-token-audience"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: kubelet-acr-token-audience
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: ClusterRole
  name: kubelet-acr-token-audience
subjects:
  - apiGroup: rbac.authorization.k8s.io
    kind: Group
    name: system:nodes
```

### Service account

Annotate the app's service account with the client ID of its managed identity and your tenant ID, then use the service account in the pod:

```yaml
apiVersion: v1
kind: ServiceAccount
metadata:
  name: my-app
  namespace: my-app
  annotations:
    kubernetes.azure.com/acr-client-id: 00000000-0000-0000-0000-000000000000
    kubernetes.azure.com/acr-tenant-id: 00000000-0000-0000-0000-000000000000
---
apiVersion: v1
kind: Pod
metadata:
  name: my-app
  namespace: my-app
spec:
  serviceAccountName: my-app
  containers:
    - name: my-app
      image: myregistry.azurecr.io/my-app:1.0.0
```

If the app also needs to sign in to other Azure services, such as a storage account, it can use the same managed identity and service account. Add the annotation `azure.workload.identity/client-id` to the service account with the same client ID, and the label `azure.workload.identity/use: "true"` to the pod.

## Kitchen sink

```hcl
  {
    name                      = "full"
    master_ip                 = "192.168.0.20"
    master_additional_ips     = ["192.168.0.21"]
    lb_ip_range               = "192.168.0.22-192.168.0.29"
    cni                       = "cilium"
    cni_options               = "--set egressGateway.enabled=true --set bpf.masquerade=true"
    load_balancer             = "cilium"
    k8s_version               = "1.33"
    master_node_cpus          = 4
    master_node_cores_per_cpu = 4
    master_node_memory        = 8192
    worker_nodes              = 3
    worker_node_cpus          = 8
    worker_node_cores_per_cpu = 8
    worker_node_memory        = 16384
    resource_reservation      = true
    vmware_host               = "esxi01.example.com"
    vmware_datastore          = "esxi01-nvme"
    vmware_csi_install        = true
    vmware_cpi_install        = true
    vmware_cpi_region         = "london"
    vmware_cpi_zone           = "rack-a"
    dns_domains               = ["example.com"]
    flux_install              = true
    azure_arc_connected       = true
    azure_arc_acr_registry    = "myregistry.azurecr.io"
    cluster_build             = "1"
  }
```

## Rebuilding a cluster

The node VMs are replaced when `cluster_build` or `cni` changes. Bump `cluster_build` (any string, e.g. `"1"` -> `"2"`) to rebuild a cluster from scratch with the current init script. Changes to the init script on their own do not trigger a rebuild.

---

## Attribute reference

| Attribute | Default | Description |
|---|---|---|
| `name` | *required* | Cluster name. Used in VM, folder, vApp, tag, kubeconfig and DNS names. |
| `master_ip` | *required* | Static IPv4 address of the master node. |
| `lb_ip_range` | *required* | `first-last` IP range for `LoadBalancer` services. |
| `cni` | *required* | `flannel` or `cilium`. |
| `cni_options` | `""` | Extra Helm `--set` flags for the CNI. |
| `load_balancer` | `metallb` | `metallb`, `cilium` (needs Cilium CNI) or `none`. |
| `load_balancer_mode` | `layer2` | How load balancer IPs are announced. `layer2` or `bgp`. |
| `bgp_peer_address` | `""` | IP address of the router to peer with. Required when `load_balancer_mode` is `bgp`. |
| `bgp_peer_asn` | `""` | AS number of the router. Required when `load_balancer_mode` is `bgp`. |
| `master_additional_ips` | `[]` | Extra static IPs on the master NIC. |
| `master_ip_cidr` | `master_ip_cidr` (`24`) | Prefix length of the static IPs. |
| `master_gateway` | `master_gateway` (DHCP) | Default gateway for the master. |
| `master_dns_servers` | `master_dns_servers` (DHCP) | DNS servers for the master. |
| `master_mtu` | `master_mtu` (unset) | MTU for the master NIC. |
| `master_node_cpus` | `4` | Master total vCPUs. |
| `master_node_cores_per_cpu` | `4` | Master cores per socket. |
| `master_node_memory` | `6144` | Master memory (MB). |
| `worker_nodes` | `0` | Number of workers. `0` makes the master schedulable. |
| `worker_node_cpus` | `8` | Worker total vCPUs. |
| `worker_node_cores_per_cpu` | `8` | Worker cores per socket. |
| `worker_node_memory` | `8192` | Worker memory (MB). |
| `resource_reservation` | `false` | Reserve CPU/memory for the cluster. |
| `cpu_mhz_per_vcpu` | `cpu_mhz_per_vcpu` (`2000`) | MHz per vCPU used for CPU reservations. |
| `k8s_version` | `latest` | `latest`, `X.Y` or `X.Y.Z`. |
| `k8s_install_git_branch` | `main` | AutoK8s branch to install from. |
| `cluster_build` | `1` | Change to force the nodes to be rebuilt. |
| `vmware_host` | `esxi_hostname` | ESXi host for the VMs. |
| `vmware_datastore` | `template_datastore` | Datastore for the VMs. |
| `vmware_network` | `vsphere_network` | Port group the VMs are connected to. |
| `vmware_csi_install` | `false` | Install the vSphere CSI driver. |
| `vmware_cpi_install` | `false` | Install the vSphere CPI (requires CSI). |
| `vmware_cpi_region` | `vmware_cpi_region` (`region-1`) | `k8s-region` tag value. |
| `vmware_cpi_zone` | `vmware_cpi_zone` (`zone-1`) | `k8s-zone` tag value. |
| `dns_domains` | `dns_wildcard_domains` (`[]`) | Domains to create `*.<name>` records for. |
| `dns_add_clusterless` | `false` | Also create the records without the cluster name. |
| `dns_add_bare` | `false` | Also create the records without the wildcard. |
| `flux_install` | `false` | Bootstrap Flux and Sealed Secrets. |
| `flux_git_repo` | `GitOps` | GitHub repo for Flux. |
| `flux_git_branch` | `main` | Branch for Flux. |
| `flux_git_path` | `clusters/<name>` | Path in the repo for this cluster. |
| `azure_arc_connected` | `false` | Connect the cluster to Azure Arc. |
| `azure_arc_subscription_id` | `azure_arc_subscription_id` | Arc subscription. |
| `azure_arc_resource_group` | `azure_arc_resource_group` | Arc resource group. |
| `azure_arc_location` | `azure_arc_location` (`uksouth`) | Arc region. |
| `azure_arc_keyvault_csi` | `true` | Install the Key Vault Secrets Provider extension. |
| `azure_arc_acr_registry` | `azure_arc_acr_registry` | Azure Container Registry that worker nodes can pull images from using workload identity, e.g. `myregistry.azurecr.io`. Requires `azure_arc_connected` and at least one worker node. |
