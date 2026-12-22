#!/usr/bin/env bash
# Fedora equivalent of the one networking.nix tweak that's a cross-distro
# boot-speed preference, not NixOS-specific config: NetworkManager is already
# Fedora Workstation's default, and sshd/systemd-resolved were declined (the
# user wants Fedora's own defaults there, not a NixOS mirror).
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
# shellcheck source=../lib/common.sh
source lib/common.sh

configure_networking() {
  # Don't block boot for ~5.5s waiting for an online network interface
  # (matches networking.nix's NetworkManager-wait-online.enable = false).
  sudo systemctl disable NetworkManager-wait-online.service 2>/dev/null || true
}

configure_networking
log "networking.sh done"
