#!/usr/bin/env bash
# Remove blue-hellfire symlinks under $HOME and optionally restore the latest backup.
#
#   ./uninstall.sh            unlink symlinks and prompt before restoring latest backup
#   ./uninstall.sh --restore  unlink symlinks and restore latest backup without asking
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
here_real="$(readlink -f "$here")"
backup_root="$HOME/.config/blue-hellfire-backup"

targets=(
  "$HOME/.config/fastfetch/config.jsonc"
  "$HOME/.config/fastfetch/compact.jsonc"
  "$HOME/.config/fastfetch/about.txt"
  "$HOME/.local/bin/hellfire-fetch"
  "$HOME/.local/bin/blue-hellfire-theme"
  "$HOME/.local/bin/blue-hellfire-extensions"
  "$HOME/.config/fish/config.fish"
  "$HOME/.config/starship.toml"
  "$HOME/.config/btop/btop.conf"
  "$HOME/.config/btop/themes/blue-hellfire.theme"
  "$HOME/.config/yazi/yazi.toml"
  "$HOME/.config/yazi/theme.toml"
  "$HOME/.config/cava/config"
  "$HOME/.config/bat/config"
  "$HOME/.config/MangoHud/MangoHud.conf"
  "$HOME/.config/qt6ct/colors/blue-hellfire.conf"
  "$HOME/.config/qt6ct/qt6ct.conf"
  "$HOME/.config/environment.d/60-blue-hellfire-qt6ct.conf"
  "$HOME/.config/nvim/colors/blue-hellfire.lua"
  "$HOME/.config/ghostty/config"
  "$HOME/.config/xdg-terminals.list"
)

for dir in "$HOME/.config/fish/conf.d" "$HOME/.local/share/backgrounds/blue-hellfire" "$HOME/.themes"; do
  [[ -d "$dir" ]] || continue
  while IFS= read -r -d '' entry; do
    targets+=("$entry")
  done < <(find "$dir" -maxdepth 1 -type l -print0)
done

removed=0
for dest in "${targets[@]}"; do
  [[ -L "$dest" ]] || continue
  target_real="$(readlink -f "$dest" 2>/dev/null || true)"
  if [[ "$target_real" == "$here_real/"* ]]; then
    rm -f -- "$dest"
    echo "Removed symlink: $dest"
    removed=$((removed + 1))
  fi
done

echo "Removed $removed blue-hellfire symlink(s)."

latest_backup=""
if [[ -d "$backup_root" ]]; then
  latest_backup="$(find "$backup_root" -mindepth 1 -maxdepth 1 -type d | sort | tail -n 1 || true)"
fi

if [[ -n "$latest_backup" ]]; then
  do_restore=0
  if [[ "${1:-}" == "--restore" ]]; then
    do_restore=1
  else
    read -r -p "Restore files from latest backup ($latest_backup)? [y/N] " answer || answer=""
    [[ "$answer" == [yY]* ]] && do_restore=1
  fi
  if ((do_restore)); then
    cp -a "$latest_backup/." "$HOME/"
    echo "Restored backup from $latest_backup"
  fi
fi
