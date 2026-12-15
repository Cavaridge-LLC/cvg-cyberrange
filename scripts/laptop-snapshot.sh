#!/usr/bin/env bash
# Usage: laptop-snapshot.sh take|restore NAME | list
# Snapshots or restores every cvg-cyberrange VM together (VirtualBox only, like laptop-link.sh).
# Running VMs keep their memory in the snapshot; restore powers each VM off, rolls it back and
# starts it headless. Bash 3.2 compatible (macOS).
set -euo pipefail
action="${1:?take, restore or list}"
name="${2:-}"
command -v VBoxManage >/dev/null || {
  echo "VBoxManage not found. For VMware, use the VMware snapshot manager or vagrant snapshot save/restore." >&2
  exit 1
}
if [[ "$action" != list && ! "$name" =~ ^[A-Za-z][A-Za-z0-9_-]{1,39}$ ]]; then
  echo "bad snapshot name '$name': start with a letter, then letters, digits, - or _ (2 to 40 characters)" >&2
  exit 1
fi

vms="$(VBoxManage list vms | sed -n 's/^"\(cvg-cyberrange-[^"]*\)".*/\1/p')"
[[ -n "$vms" ]] || { echo "no cvg-cyberrange VMs found; run make laptop first" >&2; exit 1; }

# grep reads all input (no -q), so pipefail never sees SIGPIPE from the producer.
has_snapshot() { VBoxManage snapshot "$1" list --machinereadable 2>/dev/null | grep "^SnapshotName[-0-9]*=\"$2\"$" >/dev/null; }
vm_state() { VBoxManage showvminfo "$1" --machinereadable | sed -n 's/^VMState="\(.*\)"$/\1/p'; }

# Check every VM before touching any, so the lab never ends up half snapshotted or half restored.
while read -r vm <&3; do
  case "$action" in
    take) ! has_snapshot "$vm" "$name" || { echo "$vm already has a snapshot named $name" >&2; exit 1; } ;;
    restore) has_snapshot "$vm" "$name" || { echo "$vm has no snapshot named $name" >&2; exit 1; } ;;
    list) ;;
    *) echo "unknown action: $action" >&2; exit 1 ;;
  esac
done 3<<< "$vms"

while read -r vm <&3; do
  case "$action" in
    take)
      VBoxManage snapshot "$vm" take "$name" --description "cvg-cyberrange $(date -u +%Y-%m-%dT%H:%MZ)" >/dev/null
      echo "$vm: snapshot $name taken"
      ;;
    restore)
      case "$(vm_state "$vm")" in
        running | paused | stuck) VBoxManage controlvm "$vm" poweroff >/dev/null 2>&1 || true ;;
      esac
      for _ in $(seq 1 30); do
        case "$(vm_state "$vm")" in poweroff | aborted | saved) break ;; esac
        sleep 2
      done
      VBoxManage snapshot "$vm" restore "$name" >/dev/null
      VBoxManage startvm "$vm" --type headless >/dev/null
      echo "$vm: restored to $name"
      ;;
    list)
      echo "== $vm"
      if out="$(VBoxManage snapshot "$vm" list 2>/dev/null)"; then echo "$out"; else echo "   (no snapshots)"; fi
      ;;
  esac
done 3<<< "$vms"
