# Unattended Fedora Workstation install for testing fedora/bootstrap.sh in a
# throwaway VM. Only automates the OS install itself (partitioning, user,
# package set, network) -- NOT the dotfiles bootstrap. GNOME extensions,
# gsettings/dconf, and systemd --user units all need a real logged-in
# session (dbus, XDG_RUNTIME_DIR), which a kickstart %post chroot doesn't
# have, so bootstrap.sh is run by hand after first login -- exactly like it
# will be on the real laptop. See test/README.md.

text
lang en_US.UTF-8
keyboard us
timezone America/Sao_Paulo --utc
# --bootif expects a PXE-set BOOTIF= kernel arg, which doesn't apply to
# virt-install's --location-based boot -- just activate the first NIC.
network --device=link --activate --hostname=inferna-fedora-test
firewall --disabled
selinux --enforcing

rootpw --plaintext inferna-test
user --name=tester --password=inferna-test --plaintext --groups=wheel

zerombr
clearpart --all --initlabel
autopart --type=lvm

bootloader --timeout=5
reboot

%packages
@^workstation-product-environment
git
%end

# Mount the live 9p passthrough of the host's dotfiles checkout at
# /mnt/inferna-dotfiles (persisted via fstab) -- host-side edits to
# fedora/*.sh show up immediately inside the VM, no git pull/copy needed.
%post --log=/root/inferna-kickstart-post.log
set -x
mkdir -p /mnt/inferna-dotfiles
cat >> /etc/fstab <<'EOF'
infernarepo /mnt/inferna-dotfiles 9p trans=virtio,version=9p2000.L,ro,_netdev,x-systemd.automount,nofail 0 0
EOF

cat > /etc/motd <<'EOF'

Inferna Fedora test VM -- the host's dotfiles checkout is live-mounted
(read-only) at /mnt/inferna-dotfiles; host edits appear here immediately.

Run the real test from here:
  cd /mnt/inferna-dotfiles
  ./fedora/bootstrap.sh --profile full       # or --profile dev / minimal

EOF
%end
