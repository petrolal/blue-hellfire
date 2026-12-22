#!/usr/bin/env bash
# Spins up a throwaway Fedora Workstation VM to test fedora/bootstrap.sh
# against, before wiping real hardware. Kickstart (kickstart.ks) automates
# only the base Fedora install; the host's dotfiles checkout is live-shared
# into the VM read-only via virtio-9p, so editing fedora/*.sh on the host
# shows up instantly inside the VM -- no rebuild/re-clone loop. See
# test/README.md for the full workflow and what this can't verify
# (NVIDIA/PRIME, real-GPU Plymouth rendering -- needs a live-USB test on
# the actual laptop for those).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
VM_DIR="$SCRIPT_DIR/.vm"
VM_NAME="${VM_NAME:-inferna-fedora-test}"
DISK_PATH="$VM_DIR/$VM_NAME.qcow2"
DISK_SIZE="${DISK_SIZE:-40}"
RAM_MB="${RAM_MB:-8192}"
VCPUS="${VCPUS:-4}"
ISO_PATH="${FEDORA_ISO:-${1:-}}"

log()  { printf '\033[1;33m==>\033[0m %s\n' "$*"; }
die()  { printf '\033[1;31m!!\033[0m %s\n' "$*" >&2; exit 1; }

command -v virt-install >/dev/null 2>&1 || {
  die "virt-install not found. Run this first (no permanent NixOS change needed):
  nix shell nixpkgs#virt-manager nixpkgs#virt-viewer nixpkgs#qemu nixpkgs#swtpm nixpkgs#OVMF
then re-run this script from inside that shell."
}

if [[ -z "$ISO_PATH" ]]; then
  die "Usage: $0 <path-to-Fedora-Workstation-Live-or-netinst.iso>
  (or: FEDORA_ISO=/path/to.iso $0)

Download the ISO yourself from the official Fedora Workstation download
page (fedoraproject.org/workstation/download) -- this script doesn't
fetch it for you, since the exact release/URL changes over time."
fi
[[ -f "$ISO_PATH" ]] || die "ISO not found: $ISO_PATH"

# The live initrd needs root=live:CDLABEL=<volume label> + rd.live.image to
# find and mount its own squashfs root -- without it dracut can't find a
# root filesystem at all and drops to an emergency shell. Read the label
# directly off the ISO9660 volume descriptor (no mount needed) instead of
# hardcoding one Fedora release's label.
ISO_LABEL="$(blkid -o value -s LABEL "$ISO_PATH" 2>/dev/null || true)"
[[ -n "$ISO_LABEL" ]] || die "could not read a volume label from $ISO_PATH -- is it a valid Fedora ISO?"
log "ISO volume label: $ISO_LABEL"

mkdir -p "$VM_DIR"

if virsh dominfo "$VM_NAME" >/dev/null 2>&1; then
  die "A VM named '$VM_NAME' already exists. Remove it first:
  virsh destroy $VM_NAME 2>/dev/null; virsh undefine $VM_NAME --nvram
  rm -f '$DISK_PATH'"
fi

if [[ ! -f "$DISK_PATH" ]]; then
  log "creating $DISK_SIZE GB disk at $DISK_PATH"
  qemu-img create -f qcow2 "$DISK_PATH" "${DISK_SIZE}G"
fi

[[ -e /dev/kvm ]] || log "warning: /dev/kvm not found -- install will run under emulation (slow)"

# virt-install's `--boot uefi` shorthand looks up OVMF via libvirt's firmware
# descriptors, which a plain `nix shell nixpkgs#OVMF` doesn't register on
# NixOS -- resolve the Nix store path directly and pass it explicitly.
OVMF_CODE="${OVMF_CODE:-}"
OVMF_VARS_TEMPLATE="${OVMF_VARS_TEMPLATE:-}"
for d in /nix/store/*-OVMF-[0-9]*-fd /usr/share/OVMF /usr/share/edk2/ovmf /usr/share/edk2-ovmf; do
  [[ -n "$OVMF_CODE" ]] && break
  [[ -f "$d/FV/OVMF_CODE.fd" ]] && { OVMF_CODE="$d/FV/OVMF_CODE.fd"; OVMF_VARS_TEMPLATE="$d/FV/OVMF_VARS.fd"; break; }
  [[ -f "$d/OVMF_CODE.fd" ]] && { OVMF_CODE="$d/OVMF_CODE.fd"; OVMF_VARS_TEMPLATE="$d/OVMF_VARS.fd"; break; }
done
if [[ -z "$OVMF_CODE" ]]; then
  OVMF_CODE="$(nix build --no-link --print-out-paths 'nixpkgs#OVMF.fd' 2>/dev/null | head -1)/FV/OVMF_CODE.fd"
  OVMF_VARS_TEMPLATE="$(dirname "$OVMF_CODE")/OVMF_VARS.fd"
fi
[[ -f "$OVMF_CODE" ]] || die "could not locate OVMF_CODE.fd -- run inside 'nix shell nixpkgs#OVMF' or pass OVMF_CODE=/path/to/OVMF_CODE.fd"
log "using UEFI firmware: $OVMF_CODE"

# Fedora Workstation's Live ISO doesn't have the classic netinst tree
# layout (.treeinfo, images/pxeboot/vmlinuz) virt-install's --location
# auto-detects -- its kernel/initrd live at boot/x86_64/loader/{linux,initrd}
# instead, so point --location at them explicitly. (Verified against
# Fedora-Workstation-Live-45; re-check this path if it ever changes.)
#
# --network user: QEMU usermode (SLIRP) networking. No system libvirtd is
# running here, so virt-install connects as qemu:///session, which has no
# "default" NAT network the way qemu:///system does -- user-mode works out
# of the box (outbound-only, which is all a package install needs).
log "starting virt-install for $VM_NAME (this opens a console; Ctrl+] to detach without stopping the VM)"
virt-install \
  --name "$VM_NAME" \
  --memory "$RAM_MB" \
  --vcpus "$VCPUS" \
  --osinfo detect=on,require=off \
  --disk "path=$DISK_PATH,bus=virtio" \
  --filesystem "type=mount,source=$REPO_DIR,target=infernarepo,mode=mapped,readonly=on" \
  --network user,model=virtio \
  --graphics spice \
  --boot "loader=$OVMF_CODE,loader_ro=yes,loader_type=pflash,loader_secure=no,nvram_template=$OVMF_VARS_TEMPLATE" \
  --location "$ISO_PATH,kernel=boot/x86_64/loader/linux,initrd=boot/x86_64/loader/initrd" \
  --initrd-inject="$SCRIPT_DIR/kickstart.ks" \
  --extra-args "inst.ks=file:/kickstart.ks root=live:CDLABEL=$ISO_LABEL rd.live.image console=tty0 console=ttyS0,115200n8" \
  --console pty,target_type=serial \
  --noreboot

log "Kickstart install finished. Starting the VM for first boot..."
virsh start "$VM_NAME"

cat <<EOF

Done. Connect to the desktop with:
  virt-viewer $VM_NAME   # or: virsh console $VM_NAME  (text console)

Log in as 'tester' / 'inferna-test' (test-only credentials, local VM only).
Then, in a terminal inside the VM:
  cd /mnt/inferna-dotfiles
  ./fedora/bootstrap.sh --profile full

Host edits to fedora/*.sh appear in the VM immediately (it's a live
read-only 9p share) -- no need to recreate the VM to retry a fix.

To wipe and start over from a clean Fedora install:
  virsh destroy $VM_NAME; virsh undefine $VM_NAME --nvram
  rm -f '$DISK_PATH'
  $0 "$ISO_PATH"
EOF
