#!/usr/bin/env bash
# Save or restore GNOME Shell extension settings (dconf) in gnome/extensions.dconf.
#
# Usage:
#   blue-hellfire-extensions save   Dump /org/gnome/shell/extensions/ into gnome/extensions.dconf
#   blue-hellfire-extensions load   Restore gnome/extensions.dconf into dconf
#   blue-hellfire-extensions enable <uuid>...   Add extensions to GNOME's enabled list
set -euo pipefail

script_path="$(readlink -f "${BASH_SOURCE[0]}")"
repo_root="$(cd "$(dirname "$script_path")/.." && pwd)"
dconf_file="$repo_root/gnome/extensions.dconf"

usage() {
  cat <<EOF
Usage:
  $(basename "$0") save   Snapshot GNOME extension settings to $dconf_file
  $(basename "$0") load   Restore GNOME extension settings from $dconf_file
  $(basename "$0") enable <uuid>...   Enable extensions (installed ones load now or at next login)
EOF
}

require_dconf() {
  if ! command -v dconf >/dev/null 2>&1; then
    echo "dconf command not found." >&2
    exit 1
  fi
  if [[ -z "${DBUS_SESSION_BUS_ADDRESS:-}" ]]; then
    echo "No active GNOME D-Bus session detected." >&2
    exit 1
  fi
}

save_extensions() {
  require_dconf
  # Exclude [user-theme] since blue-hellfire-theme manages the active Shell theme.
  dconf dump /org/gnome/shell/extensions/ | awk '
    /^\[user-theme\]$/ { skip = 1; next }
    /^\[/              { skip = 0 }
    !skip              { print }
  ' > "$dconf_file"
  echo "Saved GNOME extension settings to $dconf_file"
}

load_extensions() {
  require_dconf
  if [[ ! -f "$dconf_file" ]]; then
    echo "No extension preset file found at $dconf_file (run '$(basename "$0") save' first)." >&2
    exit 1
  fi
  dconf load /org/gnome/shell/extensions/ < "$dconf_file"
  echo "Restored GNOME extension settings from $dconf_file"
}

# Writes the gsettings list directly instead of 'gnome-extensions enable', which
# refuses extensions GNOME Shell hasn't loaded yet (freshly installed, on Wayland).
enable_extensions() {
  require_dconf
  local current uuid have e list=()
  current="$(gsettings get org.gnome.shell enabled-extensions)"
  mapfile -t list < <(grep -oE "'[^']+'" <<<"$current" | tr -d "'")
  for uuid in "$@"; do
    have=0
    for e in "${list[@]}"; do [[ "$e" == "$uuid" ]] && have=1; done
    ((have)) || list+=("$uuid")
  done
  gsettings set org.gnome.shell disable-user-extensions false
  gsettings set org.gnome.shell enabled-extensions "[$(printf "'%s', " "${list[@]}" | sed 's/, $//')]"
  echo "Enabled: $*"
}

case "${1:-}" in
  save) save_extensions ;;
  enable) shift; enable_extensions "$@" ;;
  load) load_extensions ;;
  ""|-h|--help) usage ;;
  *) usage >&2; exit 1 ;;
esac
