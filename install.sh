#!/usr/bin/env bash
# Install blue-hellfire ("Fedora Blue Hellfire" GNOME rice on Fedora)
# Anything replaced is copied to ~/.config/blue-hellfire-backup/<time>-<id>/ first.
#
#   ./install.sh          install, asking once before changing anything
#   ./install.sh --yes    install without asking
#
# Each dotfiles step lives in install/<name>.sh; optional installers in scripts/.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
config="$HOME/.config"

if [[ -n "${XDG_CONFIG_HOME:-}" && "$(realpath -m "$XDG_CONFIG_HOME")" != "$(realpath -m "$config")" ]]; then
  echo "XDG_CONFIG_HOME is set to $XDG_CONFIG_HOME. These dots only support ~/.config." >&2
  exit 1
fi

if [[ "${1:-}" != "--yes" ]]; then
  cat <<EOF
First, optional installers (scripts/*.sh) run — each asks separately:
  - Essentials: packages (dnf/COPR), Nerd Font, cursor, Fish as login shell
  - Dev tools: pyenv + Python, SDKMAN, nvm + Node, Terraform, Ansible, rootless Docker
  - GNOME extensions configured in gnome/extensions.dconf

Then this will symlink the GNOME dotfiles into your home folder:
  - fastfetch config & branding    -> ~/.config/fastfetch/
  - GNOME themes (Inferna, etc.)   -> ~/.themes/
  - GTK4 / GTK3 CSS overrides      -> ~/.config/gtk-{4,3}.0/gtk.css
  - Default wallpapers             -> ~/.local/share/backgrounds/inferna/
  - Theme & extension helpers      -> ~/.local/bin/inferna-{theme,extensions}
  - inferna-ring (3D GLSL ring)    -> built in ring/build/, linked to ~/.local/bin/ (skipped if no gcc/EGL-GLESv2 headers)
  - Fish base config               -> ~/.config/fish/config.fish
  - Fish conf.d snippets           -> ~/.config/fish/conf.d/inferna-*.fish
  - Fish personal files (if missing) -> fish/users/$USER.fish, ~/.config/fish/user-fish.fish
  - Starship prompt config         -> ~/.config/starship.toml
  - Inferna TUI suite              -> ~/.config/{btop,yazi,cava,bat}/
  - MangoHud & Qt6 Inferna themes  -> ~/.config/{MangoHud,qt6ct,environment.d}/
  - VS Code settings.json          -> ~/.config/Code/User/settings.json
  - Zed settings.json & theme      -> ~/.config/zed/{settings.json,themes/}
  - Ptyxis Inferna palette         -> ~/.local/share/org.gnome.Ptyxis/palettes/, set on the default profile

Anything replaced is backed up to ~/.config/blue-hellfire-backup/.
EOF
  read -r -p "Continue? [y/N] " answer || answer=""
  [[ "$answer" == [yY]* ]] || { echo "Nothing changed."; exit 0; }
fi

for script in "$here/scripts"/*.sh; do
  [[ -x "$script" ]] || continue
  echo
  "$script" "${1:-}" || echo "  $(basename "$script") failed; continuing." >&2
done
echo

mkdir -p "$config/blue-hellfire-backup"
backup="$(mktemp -d "$config/blue-hellfire-backup/$(date +%Y%m%d-%H%M%S)-XXXX")"

source "$here/install/lib.sh"
for step in fastfetch gnome ring shell tui editors terminal; do
  source "$here/install/$step.sh"
done

cat <<EOF

Done. Backups of anything replaced are in:
  $backup
EOF
