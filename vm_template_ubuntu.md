## Template VM

This Terraform vSphere Virtual Machine resource can be used to create the VM which once ready can be converted to a template. Once the VM is converted, this VM will need to be removed from config and state as Terraform will no longer recognize it.

The CPU, memory and disks configuration defined here will be overridden by the configuration of the VMs that clone this template. 

Make sure the Ubuntu ISO file is uploaded to the chosen datastore and at the path referenced below under `cdrom`.

```hcl
data "vsphere_datastore" "template_datastore" {
  name          = var.template_datastore
  datacenter_id = data.vsphere_datacenter.datacenter.id
}

data "vsphere_host" "template_host" {
  name          = var.esxi_hostname
  datacenter_id = data.vsphere_datacenter.datacenter.id
}

data "vsphere_resource_pool" "template_pool" {
  name          = "${var.esxi_hostname}/Resources"
  datacenter_id = data.vsphere_datacenter.datacenter.id
}

data "vsphere_network" "template_network" {
  name          = var.vsphere_network
  datacenter_id = data.vsphere_datacenter.datacenter.id
}

resource "vsphere_virtual_machine" "template_ubuntu_24_04" {  
  name                 = "template-ubuntu-24-04"
  resource_pool_id     = data.vsphere_resource_pool.template_pool.id
  datastore_id         = data.vsphere_datastore.template_datastore.id
  folder               = "/Non-Production/Templates"
  firmware             = "efi"
  guest_id             = "ubuntu64Guest"
  scsi_type            = "pvscsi"
  memory               = 2048
  num_cpus             = 2
  num_cores_per_socket = 2
  host_system_id       = data.vsphere_host.template_host.id
  enable_disk_uuid     = true
  enable_logging       = false
  cdrom {
    datastore_id = data.vsphere_datastore.template_datastore.id
    path         = "ISOs/ubuntu-24.04.2-live-server-amd64.iso"
  }
  network_interface {
    network_id   = data.vsphere_network.template_network.id
    adapter_type = "vmxnet3"
  }
  disk {
    unit_number      = 0
    label            = "Hard disk 0"
    size             = 128
    eagerly_scrub    = false
    thin_provisioned = true
    disk_mode        = "persistent"
  }
}
```

Create the VM and then run through the OS installation wizard. Choose the username carefully, the hostname doesn't matter so much as it will be changed to reflect the names of the VMs in vCenter.

The resource `name` property here should match the `name` property of the data block `vsphere_virtual_machine.template_ubuntu_24_04` which is used to get the `uuid` of this template VM. See: [data.tf](./data.tf).

## Post OS Install

Once the operating system is installed, you can run the below script to ensure it's up-to-date, has VMWare tools installed along with dependencies, and that the netplan configuration uses the MAC address for DHCP (otherwise it defaults to the client ID which would be the same in every clone.)

`syssetup.sh`
```bash
#!/bin/bash
set -e

if [[ $EUID -ne 0 ]]; then
    echo -e "\033[33mThis script will be restarted as root\033[0m"
    unset HISTFILE
    cat /dev/null > ~/.bash_history
    history -c
    sudo -s $0
    exit 0
else
    echo -e "\n\x1B[32mWe are root!\033[0m"
fi

# Prevent sudo from timing out

sudo -v
while true; do
  sudo -nv; sleep 1m
  kill -0 $$ 2>/dev/null || exit
done &

sudo apt update
sudo apt upgrade -y

apt install util-linux-extra tzdata -y

vmware-toolbox-cmd config set deployPkg enable-custom-scripts true

primary_interface="$(ip -o link show | awk -F': ' '$2 != "lo" {print $2; exit}')" # e.g. ens33, ens192

cat > /etc/netplan/01-netcfg.yaml <<EOL
network:
  version: 2
  ethernets:
    ${primary_interface}:
      dhcp4: true
      dhcp-identifier: mac
...
EOL
```
## Pre VM Cloning

Once you've finished installing tools and adding configuration on the template VM, you can use the below script to prep it for being cloned before shutting it down.

This script will perform the following:
- Ensures `sudo` doesn't timeout
- Cleans the apt cache
- Cleans existing SSH host keys 
- Adds start-up script to regenerate SSH host keys
- Removes machine ID (Will re-generate on next boot)
- Releases DHCP lease
- Cleans up log files, udev rules, bash history & temp files
- Zero's out free disk space, then syncs the disk
- Initiates system shutdown.

`sysprep.sh`
```bash
#!/bin/bash
set -e

if [[ $EUID -ne 0 ]]; then
    echo -e "\033[33mThis script will be restarted as root\033[0m"
    unset HISTFILE
    cat /dev/null > ~/.bash_history
    history -c
    sudo -s $0
    exit 0
else
    echo -e "\n\x1B[32mWe are root!\033[0m"
fi

# Prevent sudo from timing out

sudo -v
while true; do
  sudo -nv; sleep 1m
  kill -0 $$ 2>/dev/null || exit
done &

echo -e "\n\x1B[32mCleaning apt cache\033[0m"
sudo apt clean

echo -e "\n\x1B[32mRemoving SSH host keys\033[0m"
sudo rm -f /etc/ssh/ssh_host_*

echo -e "\n\x1B[32mCreating rc.local to regenerate SSH keys on first boot\033[0m"
sudo tee /etc/rc.local > /dev/null <<'EOF'
#!/bin/bash
# Regenerate SSH host keys if missing

if [ ! -f /etc/ssh/ssh_host_rsa_key ]; then
    echo "Regenerating SSH host keys..."
    dpkg-reconfigure openssh-server
    rm -f /etc/rc.local
fi

exit 0
EOF

sudo chmod +x /etc/rc.local

echo -e "\n\x1B[32mRemoving machine ID\033[0m"
sudo rm -f /etc/machine-id
sudo touch /etc/machine-id
sudo rm -f /var/lib/dbus/machine-id

echo -e "\n\x1B[32mCleaning DHCP leases\033[0m"
sudo rm -f /var/lib/systemd/network/*lease*

echo -e "\n\x1B[32mCleaning logs\033[0m"
sudo journalctl --rotate
sudo journalctl --vacuum-time=1s
sudo rm -rf /var/log/*.gz /var/log/*.[0-9] /var/log/*.old

echo -e "\n\x1B[32mCleaning udev rules\033[0m"
sudo rm -f /etc/udev/rules.d/70-persistent-net.rules

echo -e "\n\x1B[32mCleaning bash history\033[0m"
> /root/.bash_history
history -c
unset HISTFILE

echo -e "\n\x1B[32mCleaning temp files\033[0m"
rm -rf /tmp/*
rm -rf /var/tmp/*

echo -e "\n\x1B[32mZeroing out free space (this will take a moment)\033[0m"
sudo dd if=/dev/zero of=/EMPTY bs=1M || true
sudo rm -f /EMPTY

echo -e "\n\x1B[32mSyncing disk\033[0m"
sync

echo -e "\n\x1B[32mDone! Shutting down.\033[0m"
shutdown
```

You should run this script every time you make a change to the template VM.