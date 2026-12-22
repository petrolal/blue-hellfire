#!/usr/bin/env bash
# Fedora equivalent of nixos/modules/nvidia.nix. Optional -- only run this
# if the machine actually has an NVIDIA GPU. Uses RPM Fusion's akmod-nvidia
# (auto-rebuilding kernel module) instead of NixOS's declarative
# hardware.nvidia; PRIME offload is manual udev + env vars instead of a
# single `prime.enable = true` option.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
# shellcheck source=../lib/common.sh
source lib/common.sh

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=../../scripts/lib/hardware.sh
source "$REPO_DIR/scripts/lib/hardware.sh"

: "${PRIME_INTEL_BUS_ID:=}"
: "${PRIME_AMDGPU_BUS_ID:=}"
: "${PRIME_NVIDIA_BUS_ID:=}"

install_nvidia_driver() {
  rpmfusion_enable
  dnf_install akmod-nvidia xorg-x11-drv-nvidia-cuda nvidia-settings
  log "akmod-nvidia installed -- reboot once, then 'modinfo nvidia' to confirm it built"
}

# Matches nixos/modules/nvidia.nix's boot.kernelParams: unconditional whenever
# dotfiles.nvidia.enable is true, not just under PRIME offload.
configure_kernel_params() {
  sudo grubby --update-kernel=ALL --args="nvidia_drm.modeset=1 nvidia_drm.fbdev=1" 2>/dev/null || true
}

configure_prime() {
  [[ -n "$PRIME_NVIDIA_BUS_ID" ]] || { log "no PRIME bus IDs set, skipping offload config"; return 0; }

  mkdir -p "$HOME/.local/bin"
  cat > "$HOME/.local/bin/inferna-nvidia-offload" <<'EOF'
#!/usr/bin/env bash
# Run a command on the discrete NVIDIA GPU (Fedora equivalent of NixOS's
# hardware.nvidia.prime.offload.enableOffloadCmd / `nvidia-offload`).
export __NV_PRIME_RENDER_OFFLOAD=1
export __NV_PRIME_RENDER_OFFLOAD_PROVIDER=NVIDIA-G0
export __GLX_VENDOR_LIBRARY_NAME=nvidia
export __VK_LAYER_NV_optimus=NVIDIA_only
exec "$@"
EOF
  chmod +x "$HOME/.local/bin/inferna-nvidia-offload"
  log "Use 'inferna-nvidia-offload <command>' to run something on the NVIDIA GPU."
}

install_nvidia_driver
configure_kernel_params
configure_prime
log "nvidia.sh done"
