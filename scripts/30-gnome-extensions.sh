#!/usr/bin/env bash
# Install and enable the GNOME Shell extensions whose settings live in
# gnome/extensions.dconf (loaded by install.sh right after this runs).
# Fedora-packaged ones use sudo dnf; the rest come from extensions.gnome.org into $HOME.
#
#   ./scripts/30-gnome-extensions.sh          install, asking once before changing anything
#   ./scripts/30-gnome-extensions.sh --yes    install without asking
set -euo pipefail

repo="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/.." && pwd)"
ext_dir="$HOME/.local/share/gnome-shell/extensions"

# package -> uuid
declare -A packaged=(
  [gnome-shell-extension-blur-my-shell]=blur-my-shell@aunetx
  [gnome-shell-extension-caffeine]=caffeine@patapon.info
  [gnome-shell-extension-gamemode]=gamemodeshellextension@trsnaqe.com
)
ego=(rounded-window-corners@fxgn space-bar@luchrioh)

if [[ "${1:-}" != "--yes" ]]; then
  cat <<EOF
GNOME extensions installer — installs and enables whatever is missing:
  - sudo dnf: Blur my Shell, Caffeine, GameMode
  - extensions.gnome.org -> ~/.local/share/gnome-shell/extensions/: Rounded Window Corners Reborn, Space Bar
Newly installed extensions start after you log out and back in.
EOF
  read -r -p "Install GNOME extensions? [y/N] " answer || answer=""
  [[ "$answer" == [yY]* ]] || { echo "Skipped GNOME extensions."; exit 0; }
fi

command -v gnome-shell >/dev/null 2>&1 || { echo "gnome-extensions: GNOME Shell isn't installed." >&2; exit 1; }

missing=()
for pkg in "${!packaged[@]}"; do
  rpm -q "$pkg" >/dev/null 2>&1 || missing+=("$pkg")
done
if ((${#missing[@]})); then
  echo "Installing: ${missing[*]}"
  sudo dnf install -y "${missing[@]}"
fi

shell_major="$(gnome-shell --version | grep -oE '[0-9]+' | head -1)"
for uuid in "${ego[@]}"; do
  if [[ -d "$ext_dir/$uuid" || -d "/usr/share/gnome-shell/extensions/$uuid" ]]; then
    echo "$uuid already installed."
    continue
  fi
  echo "Downloading $uuid for GNOME $shell_major..."
  info="$(curl -fsSL "https://extensions.gnome.org/extension-info/?uuid=$uuid&shell_version=$shell_major")" || {
    echo "  no release of $uuid for GNOME $shell_major; skipping." >&2
    continue
  }
  download="$(python3 -I -c 'import json,sys; print(json.load(sys.stdin)["download_url"])' <<<"$info")"
  zip="$(mktemp --suffix=.zip)"
  curl -fsSL -o "$zip" "https://extensions.gnome.org$download"
  mkdir -p "$ext_dir/$uuid"
  unzip -oq "$zip" -d "$ext_dir/$uuid"
  rm -f "$zip"
  if [[ -d "$ext_dir/$uuid/schemas" && ! -f "$ext_dir/$uuid/schemas/gschemas.compiled" ]]; then
    glib-compile-schemas "$ext_dir/$uuid/schemas"
  fi
done

if [[ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]]; then
  "$repo/gnome/extensions-dconf.sh" enable "${packaged[@]}" "${ego[@]}"
else
  echo "No GNOME session detected; run 'inferna-extensions enable ${packaged[*]} ${ego[*]}' from GNOME." >&2
fi
