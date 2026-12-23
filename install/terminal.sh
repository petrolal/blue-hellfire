# Sourced by install.sh.

echo "Configuring Ptyxis and the Ctrl+Alt+T shortcut..."
place "$here/ptyxis/inferna.palette" "$HOME/.local/share/org.gnome.Ptyxis/palettes/inferna.palette"

if command -v dconf >/dev/null 2>&1 && [[ -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]]; then
  # Bind Ctrl+Alt+T to a new Ptyxis window (preserving any other custom shortcuts).
  term_cmd="ptyxis --new-window"
  term_kb="/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings/inferna-terminal/"
  dconf write "${term_kb}name" "'Terminal'" 2>/dev/null || true
  dconf write "${term_kb}command" "'$term_cmd'" 2>/dev/null || true
  dconf write "${term_kb}binding" "'<Control><Alt>t'" 2>/dev/null || true
  existing_kbs="$(dconf read /org/gnome/settings-daemon/plugins/media-keys/custom-keybindings 2>/dev/null || true)"
  if [[ -z "$existing_kbs" || "$existing_kbs" == "@as []" ]]; then
    dconf write /org/gnome/settings-daemon/plugins/media-keys/custom-keybindings "['$term_kb']" 2>/dev/null || true
  elif [[ "$existing_kbs" != *"$term_kb"* ]]; then
    dconf write /org/gnome/settings-daemon/plugins/media-keys/custom-keybindings "${existing_kbs%]}, '$term_kb']" 2>/dev/null || true
  fi

  # Ptyxis: Inferna palette on the default profile, and the system monospace font
  # (FiraCode Nerd Font, set by inferna-theme). Creates the profile if Ptyxis was never opened.
  if command -v ptyxis >/dev/null 2>&1; then
    ptyxis_uuid="$(gsettings get org.gnome.Ptyxis default-profile-uuid 2>/dev/null | tr -d "'")" || true
    if [[ -z "$ptyxis_uuid" ]]; then
      ptyxis_uuid="$(tr -d '-' </proc/sys/kernel/random/uuid)"
      gsettings set org.gnome.Ptyxis profile-uuids "['$ptyxis_uuid']" 2>/dev/null || true
      gsettings set org.gnome.Ptyxis default-profile-uuid "'$ptyxis_uuid'" 2>/dev/null || true
    fi
    ptyxis_profile="org.gnome.Ptyxis.Profile:/org/gnome/Ptyxis/Profiles/$ptyxis_uuid/"
    gsettings set "$ptyxis_profile" palette 'inferna' 2>/dev/null || true
    gsettings set "$ptyxis_profile" opacity 0.94 2>/dev/null || true
    gsettings set org.gnome.Ptyxis use-system-font true 2>/dev/null || true
  fi
fi
