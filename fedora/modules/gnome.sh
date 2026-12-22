#!/usr/bin/env bash
# Fedora equivalent of nixos/modules/gnome.nix's user-session half (GNOME
# Shell extensions + GSettings rice defaults). The GDM login-screen theming
# half lives in gdm-theme.sh, since it needs root and touches system files.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
# shellcheck source=../lib/common.sh
source lib/common.sh
# shellcheck source=../lib/gnome-ext.sh
source lib/gnome-ext.sh

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
: "${WITH_JUPYTER:=true}"

# Fedora ships a few of these as native packages; the rest only exist on
# extensions.gnome.org and go through install_gnome_extension (gnome-ext.sh).
DNF_EXTENSIONS=(
  gnome-shell-extension-appindicator
  gnome-shell-extension-user-theme
)
DNF_EXTENSION_UUIDS=(
  appindicatorsupport@rgcjonas.gmail.com
  user-theme@gnome-shell-extensions.gcampax.github.com
)
EGO_EXTENSIONS=(
  clipboard-indicator@tudmotu.com
  space-bar@luchrioh
  mediacontrols@GitPowerInc.github.com
  caffeine@patapon.info
  Vitals@CoreCoding.com
  rounded-window-corners@fxgn
  blur-my-shell@aunetx
  gamemodeshellextension@trsnaqe.com
  transparent-move@edjenn1998
)

install_terminal_and_desktop() {
  # ghostty is in Fedora 42+ repos; if this lands on an older release, fall
  # back to the COPR (pgdev/ghostty).
  if ! sudo dnf install -y ghostty 2>/dev/null; then
    copr_enable pgdev/ghostty
    dnf_install ghostty
  fi

  # Native GNOME archive manager.
  dnf_install file-roller

  mkdir -p "$HOME/.local/share/xdg-terminals"
  cat > "$HOME/.config/xdg-terminals.list" <<'EOF'
com.mitchellh.ghostty.desktop
EOF
}

install_extensions() {
  dnf_install "${DNF_EXTENSIONS[@]}"
  for uuid in "${EGO_EXTENSIONS[@]}"; do
    install_gnome_extension "$uuid"
  done

  install_local_gnome_extension "ai-telemetry@inferna" \
    "$REPO_DIR/nixos/pkgs/inferna-ai-telemetry/extension"

  if [[ "$WITH_JUPYTER" == "true" ]]; then
    install_local_gnome_extension "jupyter@inferna" \
      "$REPO_DIR/nixos/pkgs/inferna-jupyter/extension"
  fi
}

apply_gsettings() {
  command -v gsettings >/dev/null 2>&1 || return 0

  gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark'
  gsettings set org.gnome.desktop.interface accent-color 'orange'
  gsettings set org.gnome.desktop.interface gtk-theme 'adw-gtk3-dark'
  gsettings set org.gnome.desktop.interface cursor-theme 'Bibata-Modern-Amber'
  gsettings set org.gnome.desktop.interface cursor-size 24
  gsettings set org.gnome.desktop.interface monospace-font-name 'JetBrainsMono Nerd Font 10'
  gsettings set org.gnome.desktop.interface clock-show-weekday true
  gsettings set org.gnome.desktop.interface show-battery-percentage true

  gsettings set org.gnome.desktop.default-applications.terminal exec 'ghostty'
  gsettings set org.gnome.desktop.default-applications.terminal exec-arg '-e'

  local wallpaper="$REPO_DIR/fedora/assets/wallpapers/fedora.jpeg"
  gsettings set org.gnome.desktop.background picture-uri "file://$wallpaper"
  gsettings set org.gnome.desktop.background picture-uri-dark "file://$wallpaper"
  gsettings set org.gnome.desktop.background picture-options 'zoom'
  gsettings set org.gnome.desktop.screensaver picture-uri "file://$wallpaper"

  gsettings set org.gnome.desktop.wm.preferences button-layout 'appmenu:minimize,maximize,close'

  gsettings set org.gnome.mutter center-new-windows true
  gsettings set org.gnome.mutter dynamic-workspaces true
  gsettings set org.gnome.mutter edge-tiling true

  gsettings set org.gnome.desktop.peripherals.touchpad tap-to-click true
  gsettings set org.gnome.desktop.peripherals.touchpad natural-scroll true
  gsettings set org.gnome.desktop.peripherals.touchpad two-finger-scrolling-enabled true

  local enabled="["
  local first=true
  for uuid in "${DNF_EXTENSION_UUIDS[@]}" "${EGO_EXTENSIONS[@]}" "ai-telemetry@inferna"; do
    [[ "$first" == true ]] && first=false || enabled+=", "
    enabled+="'$uuid'"
  done
  [[ "$WITH_JUPYTER" == "true" ]] && enabled+=", 'jupyter@inferna'"
  enabled+="]"
  gsettings set org.gnome.shell enabled-extensions "$enabled" 2>/dev/null || true

  mkdir -p "$HOME/.config/environment.d"
  cat >> "$HOME/.config/environment.d/inferna.conf" <<'EOF'
QT_QPA_PLATFORMTHEME=qt6ct
XCURSOR_THEME=Bibata-Modern-Amber
XCURSOR_SIZE=24
EOF
}

install_terminal_and_desktop
install_extensions
apply_gsettings
log "gnome.sh done (reboot or re-login for enabled-extensions to take effect)"
