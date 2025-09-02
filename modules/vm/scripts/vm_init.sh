#!/bin/bash
phase="$${1:-}"

export DEBIAN_FRONTEND=noninteractive
export logPath="/var/log/7wingfly_init.log"

log() { printf "%s | %s\n" "$(date -u '+%a %d %T %Z %Y')" "$*" | tee -a "$logPath" ; }

log "Starting $phase script. Version: ${script_version}"

if [ "$phase" = "precustomization" ]; then  
  exit 0
fi

if [ "$phase" = "postcustomization" ]; then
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

  log "Starting Kubernetes install script for ${k8s_role} role !"

  export script_url="https://raw.githubusercontent.com/7wingfly/autok8s/${git_branch}/setup_${k8s_role}_node.sh"

  curl -fsSL "$script_url" -o /tmp/setup_node.sh
  chmod +x /tmp/setup_node.sh

  export SUDO_USER="${local_user}"
  export HOME="/home/${local_user}"

  flock /var/lib/dpkg/lock-frontend -c "echo 'Lock released'"

  if [ "${k8s_role}" = "master" ]; then
    /tmp/setup_node.sh \
      --k8s-load-balancer-ip-range ${k8s_lb_ip_range} \
      --k8s-cni ${k8s_cni} >> "$logPath" 2>&1
  else
    joincmd="${k8s_join_command}"

    if [[ ! $joincmd =~ ^kubeadm.join ]]; then
      log "Join command is invalid: '$joincmd'"
      exit 0
    fi

    params=($joincmd)
    master_ip=$(echo $${params[2]} | cut -d: -f1)
    token=$${params[4]}
    hash=$${params[6]}
    
    /tmp/setup_node.sh \
      --k8s-master-ip $master_ip \
      --token $token \
      --discovery-token-ca-cert-hash $hash >> "$logPath" 2>&1
  fi

  log "Complete!"
  exit 0
fi

log "Unknown or missing phase argument"
exit 1