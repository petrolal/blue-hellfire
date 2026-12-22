#!/usr/bin/env bash
# Inferna Fedora Dotfiles — Installer. Fedora counterpart of
# scripts/bootstrap.sh (NixOS); runs fedora/modules/*.sh in order, then
# ../install.sh for the shared rice layer. Mirrors scripts/bootstrap.sh's
# --profile/--yes/--gpu conventions where they make sense.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

: "${ASSUME_YES:=false}"
PROFILE="${INFERNA_PROFILE:-full}"
OVERRIDE_GPU=""

usage() {
  cat <<EOF
Inferna Fedora Installer

Usage:
  $(basename "$0") [options]

Options:
  -y, --yes               Non-interactive mode
  -p, --profile <name>    Package profile: full (default) | dev | minimal
      --gpu <vendor>      Override detected GPU vendor (intel|amd|nvidia|hybrid-intel-nvidia|hybrid-amd-nvidia|vm|generic)
      --skip-gresource    Skip the GDM gnome-shell-theme.gresource patch (Level 2); keep Level 1 dconf only
  -h, --help               Show this help message

Profiles:
  full     Everything: rice + dev/containers/gaming/3D/Ollama/Jupyter + Plymouth/GDM theming
  dev      Rice + dev/containers/daily apps (no gaming, no 3D suite, no Ollama)
  minimal  Rice only (GNOME, Plymouth, GDM, Ghostty, fish, TUI kit)

This is purely additive: it never touches anything under ../nixos/. Shared
assets (wallpaper, GDM CSS, the ring renderer source, the two GNOME
extensions, vscode-extensions/) are read from there, not copied.
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    -y|--yes) ASSUME_YES=true; shift ;;
    -p|--profile) PROFILE="$2"; shift 2 ;;
    --gpu) OVERRIDE_GPU="$2"; shift 2 ;;
    --skip-gresource) export SKIP_GRESOURCE=true; shift ;;
    -h|--help) usage; exit 0 ;;
    *) die "unknown option: $1 (see --help)" ;;
  esac
done
export ASSUME_YES

if [[ ! -f /etc/os-release ]] || ! grep -q '^ID=fedora' /etc/os-release; then
  die "this script is Fedora-only (bootstrap.sh dispatches by /etc/os-release)"
fi

# shellcheck source=../scripts/lib/hardware.sh
source "$REPO_DIR/scripts/lib/hardware.sh"
if [[ -n "$OVERRIDE_GPU" ]]; then
  DETECTED_GPU_VENDOR="$OVERRIDE_GPU"
else
  detect_gpu_system
fi
export WITH_NVIDIA=false
[[ "$DETECTED_GPU_VENDOR" == *nvidia* ]] && export WITH_NVIDIA=true

case "$PROFILE" in
  full)
    export WITH_DEV_EXTRAS=true WITH_CREATIVE3D=true WITH_DAILY_APPS=true WITH_JUPYTER=true
    RUN_GAMING=true RUN_OLLAMA=true RUN_JUPYTER=true
    ;;
  dev)
    export WITH_DEV_EXTRAS=true WITH_CREATIVE3D=false WITH_DAILY_APPS=true WITH_JUPYTER=false
    RUN_GAMING=false RUN_OLLAMA=false RUN_JUPYTER=false
    ;;
  minimal)
    export WITH_DEV_EXTRAS=false WITH_CREATIVE3D=false WITH_DAILY_APPS=false WITH_JUPYTER=false
    RUN_GAMING=false RUN_OLLAMA=false RUN_JUPYTER=false
    ;;
  *) die "unknown profile: $PROFILE (full|dev|minimal)" ;;
esac

log "Inferna Fedora bootstrap — profile=$PROFILE gpu=$DETECTED_GPU_VENDOR nvidia=$WITH_NVIDIA"
confirm "Provision this Fedora machine with the above?" || { log "aborted"; exit 0; }

cd "$SCRIPT_DIR"
run_module() { log "--- $1 ---"; bash "modules/$1"; }

run_module packages.sh
run_module networking.sh
run_module desktop.sh
run_module fonts.sh
run_module gnome.sh
run_module gdm-theme.sh
run_module plymouth.sh
[[ "$WITH_NVIDIA" == "true" ]] && run_module nvidia.sh
[[ "$RUN_GAMING" == "true" ]] && run_module gaming.sh
if [[ "$WITH_DEV_EXTRAS" == "true" ]]; then
  run_module development.sh
  run_module sdkman.sh
  run_module ai-telemetry.sh
  run_module custom-apps.sh
  run_module vscode-extensions.sh
fi
run_module containers.sh
[[ "$RUN_OLLAMA" == "true" ]] && run_module ollama.sh
[[ "$RUN_JUPYTER" == "true" ]] && run_module jupyter.sh
run_module first-login.sh
run_module package-updates.sh

log "Running ../install.sh for the shared rice layer (fish, ghostty, starship, btop, yazi, cava, bat, qt6ct, GNOME themes)..."
"$REPO_DIR/install.sh" --yes

log "Done. Reboot to see Plymouth/GDM theming and the re-logged-in GNOME Shell extensions."
