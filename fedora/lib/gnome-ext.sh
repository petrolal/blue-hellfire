#!/usr/bin/env bash
# Install/enable a GNOME Shell extension from extensions.gnome.org by UUID,
# matching the running shell version -- the Fedora analogue of nixos/modules
# pulling gnomeExtensions.<name> straight from nixpkgs. Same job as the
# well-known community `gnome-shell-extension-installer` script, inlined
# here so fedora/ has no extra runtime dependency.
#
#   source "$(dirname "${BASH_SOURCE[0]}")/../lib/gnome-ext.sh"
#   install_gnome_extension clipboard-indicator@tudmotu.com

: "${EXT_DIR:=$HOME/.local/share/gnome-shell/extensions}"

gnome_shell_version() {
  gnome-shell --version 2>/dev/null | grep -oE '[0-9]+' | head -n1
}

# install_gnome_extension <uuid>
install_gnome_extension() {
  local uuid="$1"
  local shell_ver dest info pk version_tag download_url tmp

  if [[ -d "$EXT_DIR/$uuid" ]]; then
    log "gnome extension already installed: $uuid"
  else
    shell_ver="$(gnome_shell_version)"
    [[ -n "$shell_ver" ]] || die "install_gnome_extension: gnome-shell not found on PATH"

    info="$(curl -fsSL "https://extensions.gnome.org/extension-query/?search=${uuid%%@*}")" || true
    pk="$(printf '%s' "$info" | python3 -c "
import json, sys
uuid = sys.argv[1]
data = json.load(sys.stdin)
for ext in data.get('extensions', []):
    if ext.get('uuid') == uuid:
        print(ext['pk'])
        break
" "$uuid" 2>/dev/null || true)"
    [[ -n "$pk" ]] || die "install_gnome_extension: could not resolve pk for $uuid (check the UUID)"

    version_tag="$(curl -fsSL "https://extensions.gnome.org/extension-info/?pk=${pk}&shell_version=${shell_ver}" \
      | python3 -c "import json,sys; print(json.load(sys.stdin).get('version',''))" 2>/dev/null || true)"
    [[ -n "$version_tag" ]] || die "install_gnome_extension: $uuid has no release for shell $shell_ver"

    download_url="https://extensions.gnome.org/download-extension/${uuid}.shell-extension.zip?version_tag=${version_tag}"
    tmp="$(mktemp -d)"
    curl -fsSL "$download_url" -o "$tmp/ext.zip"
    mkdir -p "$EXT_DIR/$uuid"
    unzip -q -o "$tmp/ext.zip" -d "$EXT_DIR/$uuid"
    rm -rf "$tmp"
    log "installed gnome extension: $uuid"
  fi

  dest="$EXT_DIR/$uuid"
  [[ -d "$dest/schemas" ]] && glib-compile-schemas "$dest/schemas" 2>/dev/null || true

  if [[ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]] && command -v gnome-extensions >/dev/null 2>&1; then
    gnome-extensions enable "$uuid" 2>/dev/null || true
  fi
}

# install_local_gnome_extension <uuid> <source-dir>
# For the custom extensions bundled in this repo (ai-telemetry@inferna,
# jupyter@inferna) -- copies the extension folder straight from
# nixos/pkgs/<name>/extension/ instead of downloading it.
install_local_gnome_extension() {
  local uuid="$1" src="$2" dest="$EXT_DIR/$1"
  [[ -d "$src" ]] || die "install_local_gnome_extension: $src not found"
  mkdir -p "$dest"
  cp -f "$src"/* "$dest"/
  [[ -d "$dest/schemas" ]] && glib-compile-schemas "$dest/schemas" 2>/dev/null || true
  if [[ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]] && command -v gnome-extensions >/dev/null 2>&1; then
    gnome-extensions enable "$uuid" 2>/dev/null || true
  fi
  log "installed local gnome extension: $uuid"
}
