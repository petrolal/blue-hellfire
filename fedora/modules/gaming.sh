#!/usr/bin/env bash
# Fedora equivalent of nixos/modules/gaming.nix.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
# shellcheck source=../lib/common.sh
source lib/common.sh

install_gaming() {
  rpmfusion_enable
  dnf_install steam gamemode

  # Steam Remote Play ports (matches programs.steam.remotePlay.openFirewall
  # in gaming.nix); firewalld blocks these by default on Fedora.
  if command -v firewall-cmd >/dev/null 2>&1; then
    sudo firewall-cmd --permanent --add-port=27036/tcp --add-port=27031-27036/udp
    sudo firewall-cmd --reload
  fi

  # Only a couple of nixos/modules/gaming.nix's retroarch.withCores list
  # exist as RPM Fusion libretro-* subpackages under those names (core
  # naming/availability drifts a lot release to release) -- the Flatpak
  # RetroArch bundles its own in-app core downloader, which covers the
  # full requested core set reliably instead of guessing dnf package names.
  dnf_install retroarch libretro-mgba libretro-beetle-pce-fast 2>/dev/null || true
  flatpak_install org.libretro.RetroArch
  log "RetroArch: use its Online Updater > Core Downloader for the full core set (mgba/snes9x/genesis-plus-gx/beetle-psx/beetle-pce-fast/bsnes/mupen64plus/dolphin/flycast/mesen/picodrive/ppsspp/scummvm/fbneo)"

  flatpak_install com.heroicgameslauncher.hgl net.lutris.Lutris

  # umu-launcher: no Fedora package or reliable COPR; install straight from
  # its official GitHub release .rpm (same gh_release_rpm pattern as
  # custom-apps.sh).
  run_once umu-launcher gh_release_rpm Open-Wine-Components/umu-launcher '\.fc4[0-9]\.x86_64\.rpm$'

  # xpadneo: Xbox-one wireless controller driver, needs a DKMS-built kmod.
  copr_enable atim/xpadneo
  dnf_install kmod-xpadneo akmod-xpadneo 2>/dev/null \
    || log "xpadneo COPR package name may differ -- check 'dnf search xpadneo' on this Fedora release"

  # TETR.IO Desktop: no package or stable release API, downloaded from
  # https://tetr.io/about/download/ -- not automated (URL isn't versioned).
  log "TETR.IO Desktop: download manually from https://tetr.io/about/download/"
}

install_gaming
log "gaming.sh done"
