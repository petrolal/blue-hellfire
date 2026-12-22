#!/usr/bin/env bash
# Fedora equivalent of nixos/modules/fonts.nix.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
# shellcheck source=../lib/common.sh
source lib/common.sh

install_fonts() {
  # Noto + Adwaita fonts ship in Fedora's main repos (adwaita-fonts-all and
  # google-noto-color-emoji-fonts are the current package names).
  dnf_install google-noto-sans-fonts google-noto-serif-fonts \
    google-noto-sans-cjk-fonts google-noto-color-emoji-fonts \
    adwaita-fonts-all jetbrains-mono-fonts-all

  # fira-code, hack, and meslo-lg Nerd Font variants (Fedora only ships
  # plain Fira Code/Hack, not the Nerd Font patched glyphs): fetch the
  # patched zips straight from the upstream Nerd Fonts release.
  local font_dir="$HOME/.local/share/fonts/NerdFonts"
  mkdir -p "$font_dir"
  if ! marker_done nerd-fonts; then
    local tmp
    tmp="$(mktemp -d)"
    for name in FiraCode Hack Meslo NerdFontsSymbolsOnly; do
      log "fetching $name Nerd Font"
      gh_release_download ryanoasis/nerd-fonts "^${name}\.zip$" "$tmp/$name.zip"
      unzip -q -o "$tmp/$name.zip" -d "$font_dir/$name"
    done
    rm -rf "$tmp"
    mark_done nerd-fonts
  fi

  fc-cache -f "$font_dir" >/dev/null 2>&1 || true

  mkdir -p "$HOME/.config/fontconfig"
  cat > "$HOME/.config/fontconfig/fonts.conf" <<'EOF'
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "fonts.dtd">
<fontconfig>
  <alias>
    <family>monospace</family>
    <prefer><family>JetBrainsMono Nerd Font</family><family>Noto Color Emoji</family></prefer>
  </alias>
  <alias>
    <family>sans-serif</family>
    <prefer><family>Adwaita Sans</family><family>Noto Sans</family></prefer>
  </alias>
  <alias>
    <family>serif</family>
    <prefer><family>Noto Serif</family></prefer>
  </alias>
</fontconfig>
EOF
}

install_fonts
log "fonts.sh done"
