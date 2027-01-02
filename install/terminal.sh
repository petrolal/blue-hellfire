# Sourced by install.sh.

echo "Configuring Ghostty and the Ctrl+Alt+T shortcut..."
place "$here/ghostty/config" "$config/ghostty/config"
# Default terminal for "Open in Terminal" and other xdg-terminal-exec launchers.
place "$here/ghostty/xdg-terminals.list" "$config/xdg-terminals.list"

if command -v dconf >/dev/null 2>&1 && [[ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]]; then
  # Bind Ctrl+Alt+T to a new Ghostty window (preserving any other custom shortcuts).
  term_cmd="ghostty"
  term_kb="/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/blue-hellfire-terminal/"
  dconf write "${term_kb}name" "'Terminal'" 2>/dev/null || true
  dconf write "${term_kb}command" "'$term_cmd'" 2>/dev/null || true
  dconf write "${term_kb}binding" "'<Control><Alt>t'" 2>/dev/null || true
  existing_kbs="$(dconf read /org/gnome/settings-daemon/plugins/media-keys/custom-keybindings 2>/dev/null || true)"
  if [[ -z "$existing_kbs" || "$existing_kbs" == "@as []" ]]; then
    dconf write /org/gnome/settings-daemon/plugins/media-keys/custom-keybindings "['$term_kb']" 2>/dev/null || true
  elif [[ "$existing_kbs" != *"$term_kb"* ]]; then
    dconf write /org/gnome/settings-daemon/plugins/media-keys/custom-keybindings "${existing_kbs%]}, '$term_kb']" 2>/dev/null || true
  fi
fi

if ! command -v ghostty >/dev/null 2>&1; then
  echo "  Ghostty isn't installed yet: run ./scripts/10-essentials.sh (COPR scottames/ghostty)." >&2
fi
