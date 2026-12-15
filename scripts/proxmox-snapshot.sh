#!/usr/bin/env bash
# Usage: proxmox-snapshot.sh take|restore NAME VMID... | list VMID...
# Runs on the Proxmox host (make pipes it over SSH when LAB_ACCESS=jump). Acts on every listed
# VM that exists, OPNsense included, so the whole lab moves together. Running VMs are snapshotted
# with their memory; restore rolls each VM back and starts it.
set -euo pipefail

# grep reads all input (no -q), so pipefail never sees SIGPIPE from the producer.
has_snapshot() { qm listsnapshot "$1" | grep -E "(^|[[:space:]])$2([[:space:]]|$)" >/dev/null; }

# Wrapped in main so bash has read the whole script before any qm call can touch stdin (ssh bash -s).
main() {
  action="${1:?take, restore or list}"
  shift
  command -v qm >/dev/null || { echo "qm not found: run this on the Proxmox host" >&2; exit 1; }

  if [[ "$action" != list ]]; then
    name="${1:?snapshot name}"
    shift
    if [[ ! "$name" =~ ^[A-Za-z][A-Za-z0-9_-]{1,39}$ || "$name" == current ]]; then
      echo "bad snapshot name '$name': start with a letter, then letters, digits, - or _ (2 to 40 characters)" >&2
      exit 1
    fi
  fi

  ids=()
  for id in "$@"; do
    qm status "$id" >/dev/null 2>&1 && ids+=("$id")
  done
  [[ ${#ids[@]} -gt 0 ]] || { echo "no cvg-cyberrange VMs found on this host" >&2; exit 1; }

  # Check every VM before touching any, so the lab never ends up half snapshotted or half restored.
  for id in "${ids[@]}"; do
    case "$action" in
      take) ! has_snapshot "$id" "$name" || { echo "VM $id already has a snapshot named $name" >&2; exit 1; } ;;
      restore) has_snapshot "$id" "$name" || { echo "VM $id has no snapshot named $name" >&2; exit 1; } ;;
      list) ;;
      *) echo "unknown action: $action" >&2; exit 1 ;;
    esac
  done

  for id in "${ids[@]}"; do
    vm="$(qm config "$id" | sed -n 's/^name: //p')"
    case "$action" in
      take)
        vmstate=0
        [[ "$(qm status "$id")" == "status: running" ]] && vmstate=1
        qm snapshot "$id" "$name" --vmstate "$vmstate" --description "cvg-cyberrange $(date -u +%Y-%m-%dT%H:%MZ)"
        echo "$vm ($id): snapshot $name taken"
        ;;
      restore)
        qm rollback "$id" "$name" --start 1
        echo "$vm ($id): restored to $name"
        ;;
      list)
        echo "== $vm ($id)"
        qm listsnapshot "$id"
        ;;
    esac
  done
}

main "$@"
