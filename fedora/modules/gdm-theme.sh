#!/usr/bin/env bash
# Fedora equivalent of nixos/modules/gnome.nix's GDM theming (dotfiles.gdmTheme).
#
# Level 1 (dconf gdm profile): safe, survives updates.
# Level 2 (gnome-shell-theme.gresource patch): WILL be silently reverted by
# `dnf update gnome-shell` -- there's no NixOS-style atomic per-generation
# handling on Fedora. Re-run this script (just the apply_gresource_theme
# step) after any gnome-shell update. See fedora/README.md.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
# shellcheck source=../lib/common.sh
source lib/common.sh

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
WALLPAPER="$REPO_DIR/fedora/assets/wallpapers/fedora.jpeg"
GDM_CSS="$REPO_DIR/nixos/assets/gdm/gdm.css"
BLUR_SIGMA="${BLUR_SIGMA:-42}"
BRIGHTNESS="${BRIGHTNESS:-0.65}"
GRESOURCE_PATH="/usr/share/gnome-shell/gnome-shell-theme.gresource"

apply_dconf_gdm_profile() {
  sudo mkdir -p /etc/dconf/profile /etc/dconf/db/gdm.d
  if [[ ! -f /etc/dconf/profile/gdm ]]; then
    sudo tee /etc/dconf/profile/gdm >/dev/null <<'EOF'
user-db:user
system-db:gdm
file-db:/usr/share/gdm/greeter-dconf-defaults
EOF
  fi

  sudo tee /etc/dconf/db/gdm.d/01-inferna >/dev/null <<'EOF'
[org/gnome/desktop/interface]
color-scheme='prefer-dark'
accent-color='orange'
cursor-theme='Bibata-Modern-Amber'
cursor-size=24
monospace-font-name='JetBrainsMono Nerd Font 10'
clock-show-weekday=true
show-battery-percentage=true

[org/gnome/desktop/peripherals/touchpad]
tap-to-click=true
natural-scroll=true
two-finger-scrolling-enabled=true
EOF

  sudo dconf update
}

apply_gresource_theme() {
  [[ "${SKIP_GRESOURCE:-false}" == "true" ]] && return 0
  command -v gresource >/dev/null 2>&1 || dnf_install glib2-devel
  command -v magick >/dev/null 2>&1 || dnf_install ImageMagick

  local backup="${GRESOURCE_PATH}.pre-inferna"
  [[ -f "$backup" ]] || sudo cp -a "$GRESOURCE_PATH" "$backup"

  local work
  work="$(mktemp -d)"
  mkdir -p "$work/theme"

  while IFS= read -r res; do
    local rel="${res#/org/gnome/shell/theme/}"
    mkdir -p "$work/theme/$(dirname "$rel")"
    gresource extract "$backup" "$res" > "$work/theme/$rel"
  done < <(gresource list "$backup")

  if [[ "$BLUR_SIGMA" -gt 0 ]]; then
    magick "$WALLPAPER" -blur "0x${BLUR_SIGMA}" -evaluate Multiply "$BRIGHTNESS" \
      -quality 92 "$work/theme/inferna-gdm-wallpaper.jpeg"
  else
    cp "$WALLPAPER" "$work/theme/inferna-gdm-wallpaper.jpeg"
  fi

  printf '\n' >> "$work/theme/gnome-shell-dark.css"
  cat "$GDM_CSS" >> "$work/theme/gnome-shell-dark.css"

  {
    echo '<?xml version="1.0" encoding="UTF-8"?>'
    echo '<gresources>'
    echo '  <gresource prefix="/org/gnome/shell/theme">'
    (cd "$work/theme" && find . -type f | sort | sed 's|^\./||' | while IFS= read -r f; do
      printf '    <file>%s</file>\n' "$f"
    done)
    echo '  </gresource>'
    echo '</gresources>'
  } > "$work/gnome-shell-theme.gresource.xml"

  glib-compile-resources --sourcedir="$work/theme" \
    --target="$work/gnome-shell-theme.gresource" \
    "$work/gnome-shell-theme.gresource.xml"

  sudo cp -f "$work/gnome-shell-theme.gresource" "$GRESOURCE_PATH"
  rm -rf "$work"
  log "GDM gresource theme applied (original backed up at $backup)"
}

apply_dconf_gdm_profile
apply_gresource_theme
log "gdm-theme.sh done -- restart gdm (sudo systemctl restart gdm) or reboot to see it"
