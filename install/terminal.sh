# Sourced by install.sh.

if command -v dconf >/dev/null 2>&1 && [[ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]]; then
  echo "Configuring GNOME Terminal profile and Ctrl+Alt+T shortcut..."
  # Bind Ctrl+Alt+T to open a new GNOME Terminal window (preserving any other custom shortcuts)
  term_kb="/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/inferna-terminal/"
  dconf write "${term_kb}name" "'Terminal'" 2>/dev/null || true
  dconf write "${term_kb}command" "'gnome-terminal'" 2>/dev/null || true
  dconf write "${term_kb}binding" "'<Control><Alt>t'" 2>/dev/null || true
  existing_kbs="$(dconf read /org/gnome/settings-daemon/plugins/media-keys/custom-keybindings 2>/dev/null || true)"
  if [[ -z "$existing_kbs" || "$existing_kbs" == "@as []" ]]; then
    dconf write /org/gnome/settings-daemon/plugins/media-keys/custom-keybindings "['$term_kb']" 2>/dev/null || true
  elif [[ "$existing_kbs" != *"$term_kb"* ]]; then
    dconf write /org/gnome/settings-daemon/plugins/media-keys/custom-keybindings "${existing_kbs%]}, '$term_kb']" 2>/dev/null || true
  fi

  # Load the Inferna palette into GNOME Terminal's existing default profile
  # (doesn't install gnome-terminal or create a new profile; no-op if it's not installed).
  if command -v gnome-terminal >/dev/null 2>&1; then
    # gsettings (not dconf read) so this also works before gnome-terminal has
    # ever been launched, when dconf has nothing stored yet and only the
    # schema's compiled-in default UUID exists.
    term_profile_uuid="$(gsettings get org.gnome.Terminal.ProfilesList default 2>/dev/null | tr -d "'")" || true
    if [[ -n "$term_profile_uuid" ]]; then
      dconf load "/org/gnome/terminal/legacy/profiles:/:$term_profile_uuid/" < "$here/gnome-terminal/profile.dconf" 2>/dev/null || true
    fi
  fi
fi
