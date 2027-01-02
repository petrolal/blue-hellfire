#!/usr/bin/env bash
# Install what these dotfiles configure (Fedora): packages via dnf + COPR,
# FiraCode Nerd Font and the Bibata cursor into $HOME, and Fish as login shell.
# Only missing pieces are installed; packages use sudo.
#
#   ./scripts/10-essentials.sh          install, asking once before changing anything
#   ./scripts/10-essentials.sh --yes    install without asking
set -euo pipefail

packages=(fish fastfetch python3 btop cava bat mangohud qt6ct eza zoxide fzf
  emacs neovim git ripgrep fd-find gcc make java-latest-openjdk-devel direnv maven
  adw-gtk3-theme gnome-shell-extension-user-theme unzip)
# Not in Fedora's main repos: package -> COPR
declare -A copr=([starship]=atim/starship [yazi]=lihaohong/yazi [ghostty]=scottames/ghostty)

font_dir="$HOME/.local/share/fonts/FiraCodeNerdFont"
font_url="https://github.com/ryanoasis/nerd-fonts/releases/latest/download/FiraCode.tar.xz"
cursor_dir="$HOME/.local/share/icons/Bibata-Modern-Ice"
cursor_url="https://github.com/ful1e5/Bibata_Cursor/releases/latest/download/Bibata-Modern-Ice.tar.xz"

if [[ "${1:-}" != "--yes" ]]; then
  cat <<EOF
Essentials installer — installs whatever is missing:
  - sudo dnf: fish fastfetch python3 btop cava bat mangohud qt6ct eza zoxide fzf,
    emacs, neovim, TetraVim/hell-emacs deps (git, ripgrep, fd-find, gcc, make, JDK, direnv, maven),
    adw-gtk3 theme, GNOME user-theme extension
  - sudo dnf (COPR): ghostty (scottames/ghostty), starship (atim/starship), yazi (lihaohong/yazi)
  - FiraCode Nerd Font       -> ~/.local/share/fonts/  (no sudo, your default font)
  - Bibata-Modern-Ice cursor -> ~/.local/share/icons/  (no sudo)
  - Fish as your login shell (chsh asks for your password)
EOF
  read -r -p "Install essentials? [y/N] " answer || answer=""
  [[ "$answer" == [yY]* ]] || { echo "Skipped essentials."; exit 0; }
fi

for cmd in dnf curl tar; do
  command -v "$cmd" >/dev/null 2>&1 || { echo "essentials: '$cmd' not found (this script is Fedora-only)." >&2; exit 1; }
done

missing=()
for pkg in "${packages[@]}" "${!copr[@]}"; do
  rpm -q --whatprovides "$pkg" >/dev/null 2>&1 || missing+=("$pkg")
done

if ((${#missing[@]})); then
  for pkg in "${missing[@]}"; do
    [[ -n "${copr[$pkg]:-}" ]] || continue
    if ! dnf copr --help >/dev/null 2>&1; then
      sudo dnf install -y 'dnf-command(copr)'
    fi
    echo "Enabling COPR ${copr[$pkg]} for $pkg..."
    sudo dnf copr enable -y "${copr[$pkg]}"
  done
  echo "Installing: ${missing[*]}"
  sudo dnf install -y "${missing[@]}"
else
  echo "All essential packages already installed."
fi

if fc-list : family 2>/dev/null | grep -q "FiraCode Nerd Font"; then
  echo "FiraCode Nerd Font already installed."
else
  echo "Installing FiraCode Nerd Font..."
  mkdir -p "$font_dir"
  curl -fsSL "$font_url" | tar -xJ -C "$font_dir"
  fc-cache -f "$font_dir" >/dev/null
  # Running apps keep their old font list: a terminal opened before this would fall back
  # to a proportional font (spaced-out letters, icons as boxes) once the theme switches to it.
  echo "  Close every terminal window (or log out and back in) so it picks up the new font."
fi

if [[ -f "$cursor_dir/index.theme" ]]; then
  echo "Bibata-Modern-Ice cursor already installed."
else
  echo "Installing Bibata-Modern-Ice cursor..."
  mkdir -p "$(dirname "$cursor_dir")"
  curl -fsSL "$cursor_url" | tar -xJ -C "$(dirname "$cursor_dir")"
fi

fish_path="$(command -v fish || true)"
login_shell="$(getent passwd "$USER" | cut -d: -f7)"
if [[ -n "$fish_path" && "$login_shell" != "$fish_path" ]]; then
  answer=y
  if [[ "${1:-}" != "--yes" ]]; then
    read -r -p "Make Fish ($fish_path) your login shell? [y/N] " answer || answer=""
  fi
  if [[ "$answer" == [yY]* ]]; then
    chsh -s "$fish_path" || echo "  chsh failed; run it yourself: chsh -s $fish_path" >&2
  fi
fi
