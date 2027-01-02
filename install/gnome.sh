# Sourced by install.sh.

echo "Installing GNOME themes, wallpapers, and blue-hellfire helpers..."
chmod +x "$here/gnome/apply-theme.sh" "$here/gnome/extensions-dconf.sh"
place "$here/gnome/apply-theme.sh" "$HOME/.local/bin/blue-hellfire-theme"
place "$here/gnome/extensions-dconf.sh" "$HOME/.local/bin/blue-hellfire-extensions"

if [[ -f "$here/gnome/extensions.dconf" && -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]]; then
  "$here/gnome/extensions-dconf.sh" load || true
fi

if [[ -d "$here/assets/wallpapers" ]]; then
  for wp in "$here/assets/wallpapers"/*; do
    [[ -f "$wp" ]] || continue
    place "$wp" "$HOME/.local/share/backgrounds/blue-hellfire/$(basename "$wp")"
  done
fi

if [[ -d "$here/assets/lockscreen" ]]; then
  for vid in "$here/assets/lockscreen"/*; do
    [[ -f "$vid" ]] || continue
    place "$vid" "$HOME/.local/share/backgrounds/blue-hellfire/$(basename "$vid")"
  done
fi

default_lock_video="$HOME/.local/share/backgrounds/blue-hellfire/epic-sax-guy.mkv"
if [[ -f "$default_lock_video" && -n "${DBUS_SESSION_BUS_ADDRESS:-}" ]] && command -v dconf >/dev/null 2>&1; then
  current_lock_video="$(dconf read /org/gnome/shell/extensions/live-lockscreen/background-video-path 2>/dev/null | sed "s/^'//;s/'$//")"
  if [[ -z "$current_lock_video" || ! -e "$current_lock_video" ]]; then
    dconf write /org/gnome/shell/extensions/live-lockscreen/background-video-path "'$default_lock_video'"
  fi
fi

if [[ -d "$here/gnome/themes" ]]; then
  for theme_dir in "$here/gnome/themes"/*/; do
    [[ -d "$theme_dir" ]] || continue
    theme_name="$(basename "$theme_dir")"
    place "${theme_dir%/}" "$HOME/.themes/$theme_name"
  done
fi

if [[ -d "$here/gnome/themes/Blue-Hellfire" ]]; then
  save "$config/gtk-4.0/gtk.css"
  save "$config/gtk-3.0/gtk.css"
  "$here/gnome/apply-theme.sh" Blue-Hellfire
fi
