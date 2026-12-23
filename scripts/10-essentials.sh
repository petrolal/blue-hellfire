#!/usr/bin/env bash
# Install what these dotfiles configure (Fedora): packages via dnf + COPR,
# JetBrainsMono Nerd Font and the Bibata cursor into $HOME, and Fish as login shell.
# Only missing pieces are installed; packages use sudo.
#
#   ./scripts/10-essentials.sh          install, asking once before changing anything
#   ./scripts/10-essentials.sh --yes    install without asking
set -euo pipefail

packages=(fish fastfetch btop cava bat gnome-terminal mangohud qt6ct eza zoxide fzf
  adw-gtk3-theme gnome-shell-extension-user-theme fira-code-fonts unzip)
# inferna-ring build deps
packages+=(gcc mesa-libEGL-devel libglvnd-devel libglvnd-gles libglvnd-egl zlib-ng-compat-devel mesa-libgbm-devel)
# Not in Fedora's main repos: package -> COPR
declare -A copr=([starship]=atim/starship [yazi]=lihaohong/yazi)

font_dir="$HOME/.local/share/fonts/JetBrainsMonoNerdFont"
font_url="https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.tar.xz"
cursor_dir="$HOME/.local/share/icons/Bibata-Modern-Ice"
cursor_url="https://github.com/ful1e5/Bibata_Cursor/releases/latest/download/Bibata-Modern-Ice.tar.xz"

if [[ "${1:-}" != "--yes" ]]; then
  cat <<EOF
Essentials installer — installs whatever is missing:
  - sudo dnf: fish fastfetch btop cava bat gnome-terminal mangohud qt6ct eza zoxide fzf,
    adw-gtk3 theme, GNOME user-theme extension, Fira Code, inferna-ring build deps
  - sudo dnf (COPR): starship (atim/starship), yazi (lihaohong/yazi)
  - JetBrainsMono Nerd Font  -> ~/.local/share/fonts/  (no sudo)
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

if fc-list : family 2>/dev/null | grep -q "JetBrainsMono Nerd Font"; then
  echo "JetBrainsMono Nerd Font already installed."
else
  echo "Installing JetBrainsMono Nerd Font..."
  mkdir -p "$font_dir"
  curl -fsSL "$font_url" | tar -xJ -C "$font_dir"
  fc-cache -f "$font_dir" >/dev/null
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
