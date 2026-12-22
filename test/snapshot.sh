#!/usr/bin/env bash
# Save/restore a disk-state checkpoint of the test VM so you can re-run
# fedora/bootstrap.sh against a clean Fedora install repeatedly without
# re-running the ~10min kickstart install each time.
#
#   ./snapshot.sh save     # after first boot, before running bootstrap.sh
#   ./snapshot.sh restore  # back to that checkpoint
#   ./snapshot.sh list
set -euo pipefail

VM_NAME="${VM_NAME:-inferna-fedora-test}"
SNAP_NAME="${SNAP_NAME:-clean-install}"

die() { printf '\033[1;31m!!\033[0m %s\n' "$*" >&2; exit 1; }

command -v virsh >/dev/null 2>&1 || die "virsh not found -- see test/setup-vm.sh for the nix shell command"
virsh dominfo "$VM_NAME" >/dev/null 2>&1 || die "VM '$VM_NAME' doesn't exist -- run test/setup-vm.sh first"

case "${1:-}" in
  save)
    virsh snapshot-create-as "$VM_NAME" "$SNAP_NAME" --disk-only --atomic 2>/dev/null \
      || virsh snapshot-create-as "$VM_NAME" "$SNAP_NAME"
    echo "saved snapshot '$SNAP_NAME'"
    ;;
  restore)
    virsh snapshot-revert "$VM_NAME" "$SNAP_NAME"
    echo "restored snapshot '$SNAP_NAME' -- 'virsh start $VM_NAME' if it isn't running"
    ;;
  list)
    virsh snapshot-list "$VM_NAME"
    ;;
  *)
    echo "usage: $0 {save|restore|list}" >&2
    exit 1
    ;;
esac
