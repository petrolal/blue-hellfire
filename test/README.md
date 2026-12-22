# Testing fedora/bootstrap.sh before wiping real hardware

Two tiers: a disposable VM first (fast, safe, iterate freely), then a
live-USB boot on the real laptop right before the actual install (the only
way to check the hardware-specific pieces a VM can't).

## 1. VM test

One-time setup (no permanent NixOS config change -- a transient shell):

```bash
nix shell nixpkgs#virt-manager nixpkgs#virt-viewer nixpkgs#qemu nixpkgs#swtpm nixpkgs#OVMF
```

Download a Fedora Workstation ISO yourself from
fedoraproject.org/workstation/download (the exact release/URL changes over
time, so this isn't automated), then:

```bash
./test/setup-vm.sh /path/to/Fedora-Workstation-Live-x86_64-*.iso
```

This creates a VM, runs `kickstart.ks` to do an unattended Fedora install
(partitioning, user `tester`/`inferna-test`, package set, network), and
live-shares this repo checkout into the VM **read-only** at
`/mnt/inferna-dotfiles` over virtio-9p. That share means **editing
`fedora/*.sh` on the host shows up inside the VM immediately** -- no git
push/pull, no VM rebuild, just re-run the script.

Kickstart only automates the base OS install, not the dotfiles setup:
GNOME extensions, gsettings/dconf, and the systemd `--user` units all need
a real logged-in session (dbus, `XDG_RUNTIME_DIR`), which a kickstart
`%post` chroot doesn't have. So, once it boots to the login screen:

```bash
# log in as tester / inferna-test, open a terminal
cd /mnt/inferna-dotfiles
./fedora/bootstrap.sh --profile full       # or --profile dev / minimal
```

This is exactly what you'll do on the real laptop too, so it's a faithful
test of the actual flow, not a simulation of it.

Iterating on a bug: fix the script on the host, re-run `./fedora/bootstrap.sh`
(or a single `bash fedora/modules/<name>.sh`, most are idempotent) inside
the VM. For a fully clean retry without the ~10 minute OS reinstall, save a
snapshot right after first boot and revert to it:

```bash
./test/snapshot.sh save      # once, right after first boot, before bootstrap.sh
./test/snapshot.sh restore   # as many times as you want afterward
```

Check, inside the VM, against `../fedora/README.md`'s manual checklist:
Plymouth ring on reboot, GDM themed wallpaper, the AI-telemetry/Jupyter top
bar widgets, `ring3d` in Ghostty.

## 2. What the VM can't tell you

No GPU passthrough means NVIDIA/PRIME offload, `akmod-nvidia`, and real-GPU
Plymouth rendering can't be verified in the VM. Right before committing to
the real install:

- Boot a Fedora **live USB** on the actual laptop ("Try Fedora" -- doesn't
  touch the internal disk).
- From the live session, clone this repo (`git clone -b multi-distro ...`)
  and run `fedora/bootstrap.sh` to confirm `nvidia.sh`/`gaming.sh`/
  `plymouth.sh` resolve packages and run cleanly against the real hardware.
  A live session can't prove persistence across reboots, but it catches
  real-GPU/driver problems a VM would hide.

## Safety net

The NixOS config this laptop currently runs is already pushed to
`origin/main` -- if Fedora doesn't work out, it can always be reinstalled
from the same repo.

## Cleanup

```bash
virsh destroy inferna-fedora-test 2>/dev/null
virsh undefine inferna-fedora-test --nvram
rm -f test/.vm/inferna-fedora-test.qcow2
```
