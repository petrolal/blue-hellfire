#!/usr/bin/env bash
# Install the packages these dotfiles configure (Fedora, dnf + COPR).
# Only missing packages are installed; uses sudo.
#
#   ./scripts/10-essentials.sh          install, asking once before changing anything
#   ./scripts/10-essentials.sh --yes    install without asking
set -euo pipefail

packages=(fish fastfetch btop cava bat gnome-terminal mangohud qt6ct)
# inferna-ring build deps
packages+=(gcc mesa-libEGL-devel libglvnd-devel libglvnd-gles libglvnd-egl zlib-ng-compat-devel mesa-libgbm-devel)
# Not in Fedora's main repos: package -> COPR
declare -A copr=([starship]=atim/starship [yazi]=lihaohong/yazi)

if [[ "${1:-}" != "--yes" ]]; then
  cat <<EOF
Essentials installer — installs whatever is missing with sudo dnf:
  - ${packages[*]:0:8}
  - inferna-ring build deps (gcc, EGL/GLESv2/GBM headers)
  - starship (COPR atim/starship), yazi (COPR lihaohong/yazi)
EOF
  read -r -p "Install essentials? [y/N] " answer || answer=""
  [[ "$answer" == [yY]* ]] || { echo "Skipped essentials."; exit 0; }
fi

command -v dnf >/dev/null 2>&1 || { echo "essentials: dnf not found; this script is Fedora-only." >&2; exit 1; }

missing=()
for pkg in "${packages[@]}" "${!copr[@]}"; do
  rpm -q "$pkg" >/dev/null 2>&1 || missing+=("$pkg")
done

if ((${#missing[@]} == 0)); then
  echo "All essentials already installed."
  exit 0
fi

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

if [[ "$(basename "${SHELL:-}")" != fish ]] && command -v fish >/dev/null 2>&1; then
  echo "Tip: make Fish your login shell with: chsh -s $(command -v fish)"
fi
