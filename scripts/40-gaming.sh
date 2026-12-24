#!/usr/bin/env bash
# Install the gaming stack (Fedora): Steam and everything it needs to run games,
# plus the tools the rest of these dotfiles configure for gaming (MangoHud, GameMode).
# Only missing pieces are installed; packages use sudo.
#
#   ./scripts/40-gaming.sh          install, asking once before changing anything
#   ./scripts/40-gaming.sh --yes    install without asking
#
# Steam on Fedora comes from RPM Fusion nonfree. Its package already pulls the
# 32-bit (i686) Mesa/SDL/glibc libraries Steam and Proton need, but NOT the
# 32-bit NVIDIA userspace libraries, so those are added when the RPM Fusion
# NVIDIA driver is installed; without them 32-bit games and Steam itself can't
# use the NVIDIA GPU.
set -euo pipefail

#  steam          the client (RPM Fusion nonfree), pulls the i686 runtime libraries
#  steam-devices  udev rules so controllers, Steam Deck/Index hardware work without root
#  gamescope      Valve's micro-compositor (upscaling, frame limiting, HDR)
#  gamemode       Feral GameMode daemon (CPU governor/priority boost while a game runs)
#  mangohud       FPS/frametime overlay (config: mangohud/MangoHud.conf)
packages=(steam steam-devices gamescope gamemode mangohud)

nvidia=0
if rpm -q xorg-x11-drv-nvidia >/dev/null 2>&1; then
  nvidia=1
  packages+=(xorg-x11-drv-nvidia-libs.i686)
fi

fedora="$(rpm -E %fedora)"
rpmfusion_urls=(
  "https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-${fedora}.noarch.rpm"
  "https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-${fedora}.noarch.rpm"
)

if [[ "${1:-}" != "--yes" ]]; then
  cat <<EOF
Gaming installer — installs whatever is missing:
  - RPM Fusion Steam repo (enabled, or RPM Fusion free+nonfree added if absent)
  - sudo dnf: steam (+ its 32-bit runtime libraries), steam-devices,
    gamescope, gamemode, mangohud
EOF
  ((nvidia)) && echo "  - sudo dnf: xorg-x11-drv-nvidia-libs.i686 (32-bit NVIDIA libraries; NVIDIA driver detected)"
  read -r -p "Install the gaming stack? [y/N] " answer || answer=""
  [[ "$answer" == [yY]* ]] || { echo "Skipped gaming."; exit 0; }
fi

command -v dnf >/dev/null 2>&1 || { echo "gaming: 'dnf' not found (this script is Fedora-only)." >&2; exit 1; }

missing=()
for pkg in "${packages[@]}"; do
  rpm -q "$pkg" >/dev/null 2>&1 || missing+=("$pkg")
done

if ((${#missing[@]} == 0)); then
  echo "All gaming packages already installed."
  exit 0
fi

# Steam lives in RPM Fusion nonfree. Fedora ships a disabled "rpmfusion-nonfree-steam"
# repo (fedora-workstation-repositories); enable it, or add full RPM Fusion otherwise.
if [[ " ${missing[*]} " == *" steam "* ]] && ! dnf -q repoquery steam 2>/dev/null | grep -q .; then
  if dnf -q repolist --disabled 2>/dev/null | grep -q '^rpmfusion-nonfree-steam'; then
    echo "Enabling the RPM Fusion Steam repository..."
    sudo dnf config-manager setopt rpmfusion-nonfree-steam.enabled=1
  else
    echo "Adding RPM Fusion (free + nonfree) for Fedora ${fedora}..."
    sudo dnf install -y "${rpmfusion_urls[@]}"
  fi
fi

echo "Installing: ${missing[*]}"
# A mirror that hasn't synced the latest updates answers 404 for packages the
# metadata lists (seen with i686 libs Steam pulls, e.g. lame-libs). Retry once with
# fresh metadata so dnf re-resolves mirrors from the metalink.
if ! sudo dnf install -y --refresh "${missing[@]}"; then
  echo "Install failed (often a mirror that is not in sync yet); refreshing metadata and retrying once..." >&2
  sudo dnf clean metadata
  sudo dnf install -y --refresh "${missing[@]}"
fi

echo "Gaming stack ready."
echo "  Steam: launch it once to let it update itself."
echo "  Per game (Steam → Properties → Launch Options): gamemoderun mangohud %command%"
((nvidia)) && echo "  Hybrid GPU: GNOME's \"Launch using Discrete Graphics Card\" (right-click the Steam icon) runs it on the NVIDIA GPU."
exit 0
