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

# Fedora equivalent of the shell bit of nixos/modules/users.nix (fish as the
# default login shell). Sudo stays Fedora's normal password-required
# behavior -- declined porting NixOS's passwordless wheelNeedsPassword=false.
configure_user() {
  local fish_path
  fish_path="$(command -v fish || true)"
  if [[ -n "$fish_path" && "$SHELL" != "$fish_path" ]]; then
    grep -qxF "$fish_path" /etc/shells || echo "$fish_path" | sudo tee -a /etc/shells > /dev/null
    sudo chsh -s "$fish_path" "$USER"
    log "default shell set to fish ($fish_path) -- takes effect on next login"
  fi
}

# Generically-useful bits of nixos/modules/hardware.nix that aren't
# NixOS-specific (bootloader/zram/fwupd config is handled by Anaconda/Fedora
# Workstation defaults already and isn't repeated here).
configure_hardware_extras() {
  # WebHID / QMK / VIA keyboard configurators (e.g. qmk.top, usevia.app).
  sudo tee /etc/udev/rules.d/70-inferna-qmk-via.rules > /dev/null <<'EOF'
KERNEL=="hidraw*", SUBSYSTEM=="hidraw", MODE="0666", TAG+="uaccess", TAG+="udev-acl"
EOF
  sudo udevadm control --reload-rules

  # Thermal management on Intel laptops.
  if [[ "${DETECTED_GPU_VENDOR:-}" == "intel" || "${DETECTED_GPU_VENDOR:-}" == hybrid-intel-* ]]; then
    dnf_install thermald
    sudo systemctl enable --now thermald
  fi

  # SSD trim timer.
  sudo systemctl enable --now fstrim.timer
}

configure_desktop
configure_user
configure_hardware_extras
log "desktop.sh done"
