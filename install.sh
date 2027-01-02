#!/usr/bin/env bash
# Install blue-hellfire ("Fedora Blue Hellfire" GNOME rice on Fedora)
# Anything replaced is copied to ~/.config/blue-hellfire-backup/<time>-<id>/ first.
#
#   ./install.sh                  pick optional installers with checkboxes, then confirm once
#   ./install.sh --yes            install everything without asking
#   ./install.sh --dotfiles-only  symlink dotfiles only (skip optional installers)
#
# Each dotfiles step lives in install/<name>.sh; optional installers in scripts/.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
config="$HOME/.config"

if [[ -n "${XDG_CONFIG_HOME:-}" && "$(realpath -m "$XDG_CONFIG_HOME")" != "$(realpath -m "$config")" ]]; then
  echo "XDG_CONFIG_HOME is set to $XDG_CONFIG_HOME. These dots only support ~/.config." >&2
  exit 1
fi

# path (relative to $here) | one-line label, shown in the checkbox menu below.
installers=(
  "scripts/10-essentials.sh|Essentials: packages (dnf/COPR), Nerd Font, cursor, Fish as login shell"
  "scripts/20-dev-tools.sh|Dev tools: pyenv + Python, SDKMAN + Java, nvm + Node, Terraform, Ansible, rootless Docker"
  "scripts/30-gnome-extensions.sh|GNOME extensions configured in gnome/extensions.dconf"
  "scripts/40-gaming.sh|Gaming: Steam, gamescope, GameMode, MangoHud"
  "scripts/50-ides.sh|IDEs: Eclipse Installer + Spring Tool Suite"
)
selected=()
for _ in "${installers[@]}"; do selected+=(1); done

print_dotfiles_summary() {
  cat <<EOF
This will symlink the GNOME dotfiles into your home folder:
  - fastfetch config & branding    -> ~/.config/fastfetch/ (+ hellfire-fetch -> ~/.local/bin/)
  - GNOME themes (Blue-Hellfire, etc.)   -> ~/.themes/
  - GTK4 / GTK3 CSS overrides      -> ~/.config/gtk-{4,3}.0/gtk.css
  - Default wallpapers             -> ~/.local/share/backgrounds/blue-hellfire/
  - Theme & extension helpers      -> ~/.local/bin/blue-hellfire-{theme,extensions}
  - Fish base config               -> ~/.config/fish/config.fish
  - Fish conf.d snippets           -> ~/.config/fish/conf.d/blue-hellfire-*.fish
  - Fish personal files (if missing) -> fish/users/$USER.fish, ~/.config/fish/user-fish.fish
  - Starship prompt config         -> ~/.config/starship.toml
  - Blue-Hellfire TUI suite              -> ~/.config/{btop,yazi,cava,bat}/
  - MangoHud & Qt6 Blue-Hellfire themes  -> ~/.config/{MangoHud,qt6ct,environment.d}/
  - Neovim colorscheme             -> ~/.config/nvim/colors/blue-hellfire.lua
  - Ghostty config                 -> ~/.config/ghostty/config (+ default terminal, Ctrl+Alt+T)

Anything replaced is backed up to ~/.config/blue-hellfire-backup/.
EOF
}

mode="interactive"
case "${1:-}" in
  "") ;;
  --yes) mode="yes" ;;
  --dotfiles-only) mode="dotfiles" ;;
  -h|--help)
    echo "Usage: $(basename "$0") [--yes | --dotfiles-only]"
    exit 0
    ;;
  *)
    echo "Unknown option: $1 (try --yes or --dotfiles-only)" >&2
    exit 1
    ;;
esac

if [[ "$mode" == "dotfiles" ]]; then
  for i in "${!selected[@]}"; do selected[$i]=0; done
elif [[ "$mode" == "interactive" ]]; then
  print_dotfiles_summary
  echo "Optional installers (scripts/*.sh) — pick what to also install, each asking for sudo where it needs it:"
  while true; do
    echo
    for i in "${!installers[@]}"; do
      mark=" "; [[ "${selected[$i]}" == 1 ]] && mark="x"
      printf "  [%s] %d) %s\n" "$mark" "$((i + 1))" "${installers[$i]#*|}"
    done
    read -r -p "Toggle number(s) (space-separated), 'a' all, 'n' none, Enter when done: " input || input=""
    [[ -z "$input" ]] && break
    if [[ "$input" == "a" ]]; then
      for i in "${!selected[@]}"; do selected[$i]=1; done
      continue
    elif [[ "$input" == "n" ]]; then
      for i in "${!selected[@]}"; do selected[$i]=0; done
      continue
    fi
    for tok in $input; do
      [[ "$tok" =~ ^[0-9]+$ ]] || continue
      idx=$((tok - 1))
      ((idx >= 0 && idx < ${#installers[@]})) || continue
      [[ "${selected[$idx]}" == 1 ]] && selected[$idx]=0 || selected[$idx]=1
    done
  done
  read -r -p "Continue? [y/N] " answer || answer=""
  [[ "$answer" == [yY]* ]] || { echo "Nothing changed."; exit 0; }
fi

for i in "${!installers[@]}"; do
  [[ "${selected[$i]}" == 1 ]] || continue
  script="$here/${installers[$i]%%|*}"
  [[ -x "$script" ]] || continue
  echo
  "$script" --yes || echo "  $(basename "$script") failed; continuing." >&2
done
echo

backup="$config/blue-hellfire-backup/$(date +%Y%m%d-%H%M%S)-$$"
backed_up=0

source "$here/install/lib.sh"
for step in fastfetch gnome shell tui editors terminal; do
  source "$here/install/$step.sh"
done

if ((backed_up)); then
  cat <<EOF

Done. Backups of anything replaced are in:
  $backup
EOF
else
  echo
  echo "Done. No existing files needed backup."
fi
