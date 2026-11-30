#!/usr/bin/env bash
# Run ONCE on the Proxmox host as root:  ssh root@<pve> 'bash -s' < scripts/proxmox-bootstrap.sh
# Creates user terraform@pve, role HomelabCyber, and an API token. Prints the token secret once:
# paste it into .env as PROXMOX_API_TOKEN_SECRET.
# Safe to re-run; the token is only created once.
set -euo pipefail
ROLE=HomelabCyber
USER=terraform@pve
TOKEN=homelab

PRIVS="Datastore.Allocate Datastore.AllocateSpace Datastore.AllocateTemplate Datastore.Audit \
Pool.Allocate Pool.Audit Sys.Audit Sys.Console Sys.Modify SDN.Use \
VM.Allocate VM.Audit VM.Clone VM.Config.CDROM VM.Config.Cloudinit VM.Config.CPU VM.Config.Disk \
VM.Config.HWType VM.Config.Memory VM.Config.Network VM.Config.Options VM.Console VM.Migrate VM.PowerMgmt"

# PVE 8 has VM.Monitor; PVE 9 replaced it with VM.GuestAgent.* privileges.
if pveum role add "${ROLE}Probe" -privs "VM.GuestAgent.Audit" >/dev/null 2>&1; then
  pveum role delete "${ROLE}Probe"
  PRIVS="$PRIVS VM.GuestAgent.Audit VM.GuestAgent.Unrestricted"
else
  PRIVS="$PRIVS VM.Monitor"
fi

if pveum role list --output-format json | grep -q "\"roleid\":\"$ROLE\""; then
  pveum role modify "$ROLE" -privs "$PRIVS"
else
  pveum role add "$ROLE" -privs "$PRIVS"
fi
pveum user list --output-format json | grep -q "\"userid\":\"$USER\"" || pveum user add "$USER" --comment "cvg-cyberrange automation"
pveum aclmod / -user "$USER" -role "$ROLE"
if pveum user token list "$USER" --output-format json | grep -q "\"tokenid\":\"$TOKEN\""; then
  echo "Token $USER!$TOKEN already exists. Delete it in the GUI to mint a new secret."
else
  pveum user token add "$USER" "$TOKEN" --privsep 0
fi
echo "PROXMOX_API_TOKEN_ID=$USER!$TOKEN"
