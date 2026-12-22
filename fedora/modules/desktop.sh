#!/usr/bin/env bash
# Fedora equivalent of nixos/modules/desktop.nix: locale/timezone, PipeWire
# sound, dconf, and a few QoL system tweaks. GNOME/GDM itself is handled by
# gnome.sh and gdm-theme.sh; Plymouth by plymouth.sh.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
# shellcheck source=../lib/common.sh
source lib/common.sh

: "${TIME_ZONE:=America/Sao_Paulo}"
: "${CONSOLE_KEYMAP:=us}"
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

configure_desktop() {
  dnf_install cups pipewire pipewire-pulseaudio pipewire-alsa wireplumber \
    dconf-editor gnome-tweaks gnome-extensions-app adw-gtk3-theme qt6ct

  # Fedora Workstation already ships PipeWire+WirePlumber as the default
  # audio stack and dconf as the GSettings backend -- nothing to enable here
  # beyond making sure the packages exist (above).

  # Bibata-Modern-Amber cursor theme: no Fedora package, install from the
  # upstream GitHub release (same theme name as in gnome.nix's gsettings).
  if [[ ! -d "$HOME/.local/share/icons/Bibata-Modern-Amber" ]]; then
    run_once bibata-cursor-theme bash -c "
      tmp=\$(mktemp -d)
      curl -fsSL -o \"\$tmp/bibata.tar.xz\" https://github.com/ful1e5/Bibata_Cursor/releases/latest/download/Bibata-Modern-Amber.tar.xz
      mkdir -p '$HOME/.local/share/icons'
      tar -xJf \"\$tmp/bibata.tar.xz\" -C '$HOME/.local/share/icons'
      rm -rf \"\$tmp\"
    "
  fi

  sudo timedatectl set-timezone "$TIME_ZONE"
  sudo localectl set-keymap "$CONSOLE_KEYMAP"

  # Screen recorder: gpu-screen-recorder has no Fedora package; build from
  # source (https://git.dec05eba.com/gpu-screen-recorder) or use GNOME's
  # built-in Shell screen recording (Ctrl+Shift+Alt+R) as the practical
  # Fedora fallback -- not automated here.

  mkdir -p "$HOME/.config/environment.d"
  cat > "$HOME/.config/environment.d/inferna.conf" <<EOF
INFERNA_DOTFILES=$REPO_DIR
EOF
}

configure_desktop
log "desktop.sh done"
