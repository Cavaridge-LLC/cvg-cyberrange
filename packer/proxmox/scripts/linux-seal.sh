#!/usr/bin/env bash
# Prepare a Linux template for cloning with cloud-init (Proxmox NoCloud drive).
set -euxo pipefail
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y qemu-guest-agent cloud-init python3 sudo
systemctl enable qemu-guest-agent
# Remove installer-time cloud-init and netplan leftovers so clones take Proxmox cloud-init settings.
rm -f /etc/cloud/cloud.cfg.d/99-installer.cfg \
      /etc/cloud/cloud.cfg.d/subiquity-disable-cloudinit-networking.cfg \
      /etc/cloud/cloud.cfg.d/90-installer-network.cfg \
      /etc/netplan/00-installer-config.yaml
echo 'datasource_list: [NoCloud, ConfigDrive, None]' >/etc/cloud/cloud.cfg.d/99-pve.cfg
cloud-init clean --logs --seed
truncate -s 0 /etc/machine-id
rm -f /var/lib/dbus/machine-id
ln -sf /etc/machine-id /var/lib/dbus/machine-id
rm -f /etc/ssh/ssh_host_*
# Regenerate host keys on first boot of each clone.
cat >/etc/systemd/system/regen-ssh-hostkeys.service <<'UNIT'
[Unit]
Description=Regenerate SSH host keys
Before=ssh.service
ConditionPathExists=!/etc/ssh/ssh_host_ed25519_key
[Service]
Type=oneshot
ExecStart=/usr/bin/ssh-keygen -A
[Install]
WantedBy=multi-user.target
UNIT
systemctl enable regen-ssh-hostkeys.service
apt-get clean
sync
