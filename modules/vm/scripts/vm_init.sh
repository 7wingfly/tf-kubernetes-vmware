#!/bin/bash
phase="$${1:-}"

export DEBIAN_FRONTEND=noninteractive
export logPath="/var/log/k8s_vm_init.log"

log() { printf "%s | %s\n" "$(date -u '+%a %d %T %Z %Y')" "$*" | tee -a "$logPath" ; }

log "Starting $phase script. Cluster Build: ${cluster_build}"

mount="/mnt/disk2"

## Pre Customization Script

if [ "$phase" = "precustomization" ]; then
  if [ "${k8s_role}" = "master" ]; then
    # Format and mount disk 2
    disk2="/dev/sdb"    
    partition="$${disk2}1"
    fstype="ext4"

    if [[ ! -b "$disk2" ]]; then
      log "Block device $disk2 not found."
      exit 0
    fi

    if lsblk -no MOUNTPOINT "$disk2" | grep -q .; then
      log "$disk2 is mounted already."
      exit 0
    fi

    if [[ -z "$(lsblk -no NAME "$disk2" | tail -n +2)" ]]; then
      log "Creating partitions on $disk2"
      wipefs -a "$disk2" >/dev/null 2>&1 || true
      parted -s "$disk2" mklabel gpt
      parted -s -a optimal "$disk2" mkpart primary "$fstype" 0% 100%
      partprobe "$disk2" || true
      udevadm settle || true
    else
      log "Partitions already present on $disk2; leaving them as-is."
    fi

    if [[ -z "$(lsblk -no FSTYPE "$partition" 2>/dev/null)" ]]; then
      log "Formatting partition $partition on $disk2"
      mkfs."$fstype" -q -F -L "Data Disk" "$partition" 2>>"$logPath"
    else
      log "$partition already has a filesystem; not reformatting."
    fi

    uuid="$(blkid -s UUID -o value "$partition" 2>>"$logPath")"
    fstab_entry="UUID=$uuid $mount $fstype defaults,nofail 0 2"

    if ! grep -qE "^\s*UUID=$uuid\s" /etc/fstab; then
      echo "$fstab_entry" >> /etc/fstab
      log "Added: $fstab_entry to /etc/fstab"
      systemctl daemon-reload
    else
      log "Entry for UUID $uuid already present in /etc/fstab."
    fi

    if mountpoint -q "$mount"; then
      log "$mount is already mounted."
    else
      log "Mounting to $mount."
      mkdir -p /mnt/disk2      
      mount -U "$uuid" "$mount" || true
    fi

    log "Disk configuration complete."
    log "Deferring network configuration to postcustomization"
  fi

  # If timesync is disabled, the guest clock can be stale/behind at early boot and only gets corrected once NTP
  # reaches out over the network - VMware's post-customize-guest.sh checks current time against the
  # /.guest-customization-post-reboot-pending marker's timestamp to detect a completed reboot, so if that check
  # runs before NTP has stepped the clock forward, it wrongly concludes the reboot hasn't happened yet and skips
  # running postcustomization entirely.
  log "VMWare Time Sync Service status: $(vmware-toolbox-cmd timesync status)"

  log "Pre-customization complete!"
  exit 0
fi

## Post Customization Script

if [ "$phase" = "postcustomization" ]; then
  if [ "${k8s_version}" = "Unknown" ]; then
    log "Kubernetes version is set to 'Unknown'. If this is a worker node, the master node may not be available or powered on. Exiting postcustomization script."
    exit 1
  fi
  
  primary_interface="$(ip -o link show | awk -F': ' '$2 != "lo" {print $2; exit}')" # e.g. ens33, ens192
  
  log "Primary network interface: $primary_interface"

  if [ "${k8s_role}" = "master" ]; then    
    log "Starting network configuration for static IP addresses (postcustomization)."

    IFS=',' read -r -a ip_addresses_array <<< "${primary_ip_address},${additional_ip_addresses}"

    cidr_list=""
    for ip in "$${ip_addresses_array[@]}"; do
      [ -n "$ip" ] && cidr_list+="$${ip}/${ip_cidr}, "
    done
    cidr_list="$${cidr_list%, }" # trim trailing ", "
    
    gateway="${ip_gateway}"
    dns_servers="${dns_servers}"

    # Wait for DHCP to provide gateway and DNS servers if not provided in variables.tf
    for i in $(seq 1 60); do
      if [ -z "$gateway" ]; then
        gateway="$(ip -o -4 route show default dev "$primary_interface" | awk '$2 == "via" {print $3; exit}')"
      fi
      if [ -z "$dns_servers" ]; then
        dns_servers="$(resolvectl dns "$primary_interface" 2>/dev/null | cut -d: -f2- | xargs | sed 's/ /, /g')"
      fi
      if [ -n "$gateway" ] && [ -n "$dns_servers" ]; then
        break
      fi
      sleep 1
    done

    if [ -z "$gateway" ] || [ -z "$dns_servers" ]; then
      log "ERROR: Gateway and/or DNS servers were not configured or provided by DHCP (gateway: '$gateway', DNS servers: '$dns_servers'). Set master_gateway and master_dns_servers, or check DHCP. Exiting."
      exit 1
    fi

    log "Using gateway: $gateway, DNS servers: $dns_servers"
    
    netplan_mtu=""
    if [ -n "${mtu}" ]; then
      netplan_mtu="      mtu: ${mtu}"
    fi

    rm -f /etc/netplan/*

    export netplan_file="/etc/netplan/99-zz-k8s-static.yaml"
    log "Writing netplan configuration to $netplan_file"

    cat <<EOF > $netplan_file
network:
  version: 2
  ethernets:
    $${primary_interface}:
      dhcp4: false
      dhcp6: false
      addresses: [$${cidr_list}]
      accept-ra: false
      routes:
        - to: default
          via: $${gateway}
      nameservers:
        search: [${dns_search_domain}]
        addresses: [$${dns_servers}]
$${netplan_mtu}

EOF
    chmod 600 $netplan_file

    log "Netplan configuration written to $netplan_file"

    netplan generate >> "$logPath" 2>&1 || true
    netplan apply >> "$logPath" 2>&1 || true

    log "Ran netplan generate/apply"

    log "Removing DHCP-assigned IPv4 addresses on $primary_interface if present"
    for addr in $(ip -4 addr show dev "$primary_interface" | awk '/dynamic/ {print $2}'); do
      if [ -n "$addr" ]; then
        ip addr del "$addr" dev "$primary_interface" >/dev/null 2>&1 || true
        log "Removed DHCP address $addr from $primary_interface"
      fi
    done
  fi

  log "Flushing IPv6 addresses on $primary_interface and disabling IPv6 via sysctl"
  ip -6 addr flush dev "$primary_interface" >/dev/null 2>&1 || true

  cat > /etc/sysctl.d/99-disable-ipv6.conf <<SYSCTL
net.ipv6.conf.all.disable_ipv6 = 1
net.ipv6.conf.default.disable_ipv6 = 1
net.ipv6.conf.$primary_interface.disable_ipv6 = 1
SYSCTL

  sysctl --system >> "$logPath" 2>&1 || true
  log "IPv6 disabled (persisted in /etc/sysctl.d/99-disable-ipv6.conf)"

  log "Getting network status:"
  networkctl status >> "$logPath" 2>&1 || true
  log "Checking internet access ..."
  for i in $(seq 1 60); do
    if ping -c1 -W1 1.1.1.1 >/dev/null 2>&1 || curl -sSfI http://archive.ubuntu.com >/dev/null; then
      log "We have internets!"
      break
    fi
    sleep 2
  done

  log "Removing unattend-upgrades"

  sudo systemctl kill unattended-upgrades.service
  sudo systemctl disable unattended-upgrades.service
  sudo apt-get purge unattended-upgrades -y || true

  log "Starting Kubernetes install script for ${k8s_role} role !"

  export base_url="https://raw.githubusercontent.com/7wingfly/autok8s/${git_branch}"

  curl -fsSL "$base_url/setup_${k8s_role}_node.sh" -o /tmp/install_k8s.sh
  chmod +x /tmp/install_k8s.sh

  if [ "${k8s_vmware_csi_install}" = true ]; then
    curl -fsSL "$base_url/vmware/vmware_setup_${k8s_role}_node.sh" -o /tmp/install_vmware_csi_cpi.sh
    chmod +x /tmp/install_vmware_csi_cpi.sh
  fi

  # These env vars don't exist when this script is executed by VMWare
  export SUDO_USER="${local_user}"
  export HOME="/home/${local_user}"
  
  export cloud_provider=$([[ "${k8s_vmware_cpi_install}" == true ]] && echo "external" || echo "")

  flock /var/lib/dpkg/lock-frontend -c "echo 'Lock released'"

  if [ "${k8s_role}" = "master" ]; then
    pvroot="$mount/persistentvolumes"

    /tmp/install_k8s.sh \
      --k8s-version ${k8s_version} \
      --k8s-cluster-name ${k8s_cluster_name} \
      --k8s-cni ${k8s_cni} \
      --k8s-cni-options "${k8s_cni_options}" \
      --k8s-load-balancer ${k8s_load_balancer} \
      --k8s-load-balancer-mode ${k8s_load_balancer_mode} \
      --k8s-load-balancer-ip-range ${k8s_load_balancer_ip_range} \
      --k8s-bgp-peer-address "${k8s_bgp_peer_address}" \
      --k8s-bgp-peer-asn "${k8s_bgp_peer_asn}" \
      --k8s-allow-master-node-schedule ${k8s_allow_master_schedule} \
      --k8s-cloud-provider "$cloud_provider" \
      --nfs-default-storage-class true \
      --nfs-share-path $pvroot/nfs \
      --smb-share-path $pvroot/smb \
      --flux-install ${flux_install} \
      --flux-git-org ${flux_git_org} \
      --flux-git-repo ${flux_git_repo} \
      --flux-git-branch ${flux_git_branch} \
      --flux-git-path ${flux_git_path} \
      --flux-git-auth-method https \
      --flux-git-https-username ${flux_git_https_username} \
      --flux-git-https-password ${flux_git_https_password} \
      --flux-git-https-use-token-auth true \
      >> "$logPath" 2>&1

    if [ "${k8s_vmware_csi_install}" = true ]; then
      /tmp/install_vmware_csi_cpi.sh \
        --vcenter-host ${k8s_vmware_csi_cpi_vcenter_hostname} \
        --vcenter-username ${k8s_vmware_csi_cpi_vcenter_username} \
        --vcenter-password ${k8s_vmware_csi_cpi_vcenter_password} \
        --vcenter-insecure true \
        --install-vsphere-cpi-driver ${k8s_vmware_cpi_install} \
        --vsphere-cpi-tag-category-region ${k8s_vmware_cpi_region_tag_category} \
        --vsphere-cpi-tag-category-zone ${k8s_vmware_cpi_zone_tag_category} \
        --vsphere-cpi-tag-region ${k8s_vmware_cpi_region_tag} \
        --vsphere-cpi-tag-zone ${k8s_vmware_cpi_zone_tag} \
        >> "$logPath" 2>&1
    fi

    export flux_sealed_secrets_cert_b64=${flux_sealed_secrets_cert}

    if [[ -n "$flux_sealed_secrets_cert_b64" ]]; then
      log "Restoring Sealed-Secrets certificate from backup."
      export KUBECONFIG="/etc/kubernetes/admin.conf"
      export secretFile="/tmp/sealed-secrets-backup.yaml"

      log "Deleting existing Sealed-Secrets Secret ..."
      kubectl delete secret -n flux-system -l sealedsecrets.bitnami.com/sealed-secrets-key=active >> "$logPath" 2>&1 || true
      
      log "Applying restored Sealed-Secrets Secret ..."
      echo $flux_sealed_secrets_cert_b64 | base64 -d > $secretFile
      kubectl apply -f $secretFile >> "$logPath" 2>&1

      log "Restarting Sealed-Secrets Deployment ..."
      kubectl rollout restart deployment sealed-secrets-controller -n flux-system >> "$logPath" 2>&1
    fi

    if [ "${azure_arc_connected}" = true ]; then
      log "Connecting Kubernetes cluster to Azure Arc."
      export KUBECONFIG=/etc/kubernetes/admin.conf

      if ! command -v az &> /dev/null; then
        log "Installing Azure CLI."
        curl -sL https://aka.ms/InstallAzureCLIDeb | bash >> "$logPath" 2>&1
      else
        log "Azure CLI is already installed."
      fi

      log "Logging in to Azure CLI using service principal."
      az login --service-principal \
        -u "${azure_arc_client_id}" \
        -p "${azure_arc_client_secret}" \
        --tenant "${azure_arc_tenant_id}" \
        --subscription "${azure_arc_subscription_id}" >> "$logPath" 2>&1

      if [ $? -ne 0 ]; then
        log "Azure CLI login failed. Exiting."
        exit 1
      fi

      trap 'az logout >/dev/null 2>&1' EXIT

      log "Adding Azure Arc extension"  
      az extension add --name connectedk8s --upgrade --yes >> "$logPath" 2>&1
      
      log "Connecting cluster to Azure Arc with name: ${azure_arc_resource_name}, resource group: ${azure_arc_resource_group}"
      az connectedk8s connect \
        --yes \
        --name ${azure_arc_resource_name} \
        --resource-group ${azure_arc_resource_group} \
        --location ${azure_arc_location} \
        --subscription ${azure_arc_subscription_id} \
        --enable-oidc-issuer \
        --enable-workload-identity \
        --infrastructure vsphere \
        --onboarding-timeout 1200 >> "$logPath" 2>&1

      if [ $? -ne 0 ]; then
        log "Failed to connect cluster to Azure Arc. Exiting."
        exit 1
      fi

      log "Enabling Azure Arc features: cluster-connect and azure-rbac"
      az connectedk8s enable-features \
        --name ${azure_arc_resource_name} \
        --resource-group ${azure_arc_resource_group} \
        --features cluster-connect azure-rbac >> "$logPath" 2>&1 || log "WARNING: Failed to enable Azure Arc features."

      if [ "${azure_arc_keyvault_csi}" = true ]; then
        log "Installing Azure Key Vault Secrets Provider extension."
        az extension add --name k8s-extension --upgrade --yes >> "$logPath" 2>&1
        az k8s-extension create --name akvsecretsprovider \
          --extension-type Microsoft.AzureKeyVaultSecretsProvider \
          --cluster-name "${azure_arc_resource_name}" \
          --cluster-type connectedClusters \
          --resource-group "${azure_arc_resource_group}" \
          --configuration-settings secrets-store-csi-driver.enableSecretRotation=true \
                                    secrets-store-csi-driver.rotationPollInterval=2m \
                                    secrets-store-csi-driver.syncSecret.enabled=true \
          >> "$logPath" 2>&1 \
          || log "WARNING: Key Vault Secrets Provider extension install failed."
      fi

      log "Adding Azure Arc OIDC issuer to kube-apiserver manifest for workload identity support."
      export azure_oidc_issuer_url=$(az connectedk8s show \
        --name ${azure_arc_resource_name} \
        --resource-group ${azure_arc_resource_group} \
        --query "oidcIssuerProfile.issuerUrl" -o tsv 2>> "$logPath")        
      if [[ -n "$azure_oidc_issuer_url" ]]; then
        sed -i "s|^\(\s*\)- --service-account-issuer=https://kubernetes.default.svc.cluster.local|\1- --service-account-issuer=$azure_oidc_issuer_url\n\1- --service-account-issuer=https://kubernetes.default.svc.cluster.local|" /etc/kubernetes/manifests/kube-apiserver.yaml
        log "Added OIDC issuer $azure_oidc_issuer_url to kube-apiserver."

        # The manifest edit makes kubelet restart kube-apiserver. If cilium-operator restarts before the API server is
        # ready again it permanently disables its Gateway API controller, so wait and then restart it cleanly.
        if [ "${k8s_cni}" = "cilium" ]; then
          log "Waiting for kube-apiserver to restart with the new OIDC issuer ..."
          apiserver_ready=false
          for _ in $(seq 1 60); do
            if pgrep -ax kube-apiserver | grep -qF -- "--service-account-issuer=$azure_oidc_issuer_url" \
              && kubectl get --raw=/readyz --request-timeout=5s >/dev/null 2>&1; then
              apiserver_ready=true
              break
            fi
            sleep 5
          done

          if [ "$apiserver_ready" = true ]; then
            log "Restarting Cilium Operator ..."
            kubectl rollout restart deployment cilium-operator -n kube-system >> "$logPath" 2>&1 \
              && kubectl rollout status deployment cilium-operator -n kube-system --timeout=5m >> "$logPath" 2>&1 \
              || log "WARNING: Failed to restart Cilium Operator. Gateway API may not work until it is restarted."
          else
            log "WARNING: kube-apiserver was not ready in time. Cilium Operator was not restarted, so Gateway API may not work."
          fi
        fi
      else
        log "Failed to retrieve OIDC issuer URL."
      fi
    fi
  else    
    /tmp/install_k8s.sh \
      --k8s-version ${k8s_version} \
      --k8s-master-ip ${k8s_join_ip} \
      --token ${k8s_join_token} \
      --discovery-token-ca-cert-hash ${k8s_join_cert_hash} \
      --k8s-cloud-provider "$cloud_provider" \
      >> "$logPath" 2>&1

    if [ -n "${azure_arc_acr_registry}" ]; then
      log "Installing the ACR credential provider for ${azure_arc_acr_registry}"

      plugin_url="https://github.com/kubernetes-sigs/cloud-provider-azure/releases/download/v1.37.7/azure-acr-credential-provider-linux-amd64"
      plugin_sha="c9d0a008fb38c3d2a539e1d3acb3348afc0e751b916860bd84bfd3eb6244e586"
      plugin_dir="/usr/local/bin/credential-providers"

      cat <<EOF > /etc/kubernetes/acr-credential-provider.json
{
  "cloud": "AzurePublicCloud",
  "tenantId": "${azure_arc_tenant_id}",
  "useManagedIdentityExtension": true
}
EOF

      cat <<EOF > /etc/kubernetes/credential-provider.yaml
apiVersion: kubelet.config.k8s.io/v1
kind: CredentialProviderConfig
providers:
  - name: acr-credential-provider
    apiVersion: credentialprovider.kubelet.k8s.io/v1
    matchImages:
      - ${azure_arc_acr_registry}
    defaultCacheDuration: 10m
    args:
      - /etc/kubernetes/acr-credential-provider.json
    tokenAttributes:
      serviceAccountTokenAudience: api://AzureADTokenExchange
      cacheType: ServiceAccount
      requireServiceAccount: true
      requiredServiceAccountAnnotationKeys:
        - kubernetes.azure.com/acr-client-id
        - kubernetes.azure.com/acr-tenant-id
EOF

      if curl -fsSL --retry 3 "$plugin_url" -o /tmp/acr-credential-provider 2>> "$logPath" \
        && echo "$plugin_sha  /tmp/acr-credential-provider" | sha256sum -c >> "$logPath" 2>&1 \
        && install -D -m 0755 /tmp/acr-credential-provider "$plugin_dir/acr-credential-provider"; then
        echo "KUBELET_EXTRA_ARGS=\"--image-credential-provider-config=/etc/kubernetes/credential-provider.yaml --image-credential-provider-bin-dir=$plugin_dir\"" > /etc/default/kubelet
        systemctl restart kubelet
      else
        log "WARNING: ACR credential provider install failed. Images from ${azure_arc_acr_registry} will not pull on this node."
      fi
    fi

    if [ "${k8s_vmware_csi_install}" = true ]; then
      /tmp/install_vmware_csi_cpi.sh \
        --vcenter-host ${k8s_vmware_csi_cpi_vcenter_hostname} \
        --vcenter-username ${k8s_vmware_csi_cpi_vcenter_username} \
        --vcenter-password ${k8s_vmware_csi_cpi_vcenter_password} \
        --vcenter-insecure true \
        --vsphere-cpi-create-tags false \
        --vsphere-cpi-tag-category-region ${k8s_vmware_cpi_region_tag_category} \
        --vsphere-cpi-tag-category-zone ${k8s_vmware_cpi_zone_tag_category} \
        --vsphere-cpi-tag-region ${k8s_vmware_cpi_region_tag} \
        --vsphere-cpi-tag-zone ${k8s_vmware_cpi_zone_tag} \
        >> "$logPath" 2>&1
    fi
  fi

  log "Post-customization complete!"
  exit 0
fi

log "Unknown or missing phase argument"
exit 0