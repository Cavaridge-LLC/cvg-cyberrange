#!/usr/bin/env bash
# Usage: laptop-link.sh off|on
# Unplugs (off) or replugs (on) adapter 1, the NAT/management NIC, on every cvg-cyberrange VM.
# Off = lab sealed: only the labnet network remains. VirtualBox only; see docs for VMware.
set -euo pipefail
state="${1:?off or on}"
command -v VBoxManage >/dev/null || { echo "VBoxManage not found. For VMware, disconnect Network Adapter 1 in each VM's settings." >&2; exit 1; }
VBoxManage list runningvms | sed -n 's/^"\(cvg-cyberrange-[^"]*\)".*/\1/p' | while read -r vm; do
  VBoxManage controlvm "$vm" setlinkstate1 "$state"
  echo "$vm: adapter 1 $state"
done
