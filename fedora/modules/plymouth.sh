#!/usr/bin/env bash
# Fedora equivalent of nixos/modules/plymouth.nix + pkgs/inferna-ring +
# pkgs/inferna-plymouth: builds the same C/GLSL ring renderer from source
# and reuses it to pre-render the boot-splash frames, exactly like
# pkgs/inferna-plymouth/default.nix's buildPhase does at Nix build time --
# here it just happens at install time instead.
#
# WILL be silently reverted by `dnf update plymouth` (theme files live under
# /usr/share/plymouth/themes, not touched by that update, but a plymouth
# package bump can reset the default theme pointer) -- re-run this script
# after updating plymouth. See fedora/README.md.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
# shellcheck source=../lib/common.sh
source lib/common.sh

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
# shellcheck source=../../scripts/lib/hardware.sh
source "$REPO_DIR/scripts/lib/hardware.sh"
RING_SRC="$REPO_DIR/nixos/pkgs/inferna-ring"
# Fedora gets its own ring shape (a twin-loop "figure-8" echoing the Fedora
# wallpaper's infinity motif) instead of NixOS's single hexagram ring -- same
# main.c driver (reused, not NixOS-specific), different ring.frag.
RING_FRAG="$REPO_DIR/fedora/assets/ring-fedora.frag"
THEME_SRC="$REPO_DIR/nixos/pkgs/inferna-plymouth"
THEME_DIR="/usr/share/plymouth/themes/inferna"
RING_BIN="/usr/local/bin/inferna-ring"

build_inferna_ring() {
  # GLESv2/EGL headers+libs come from libglvnd on current Fedora (there is
  # no standalone mesa-libGLES package); zlib-devel is now zlib-ng-compat-devel.
  dnf_install gcc mesa-libEGL-devel libglvnd-devel libglvnd-gles libglvnd-egl \
    zlib-ng-compat-devel mesa-libgbm-devel

  local work
  work="$(mktemp -d)"
  cp "$RING_SRC/main.c" "$work/"
  cp "$RING_FRAG" "$work/ring.frag"
  local share_dir="/usr/local/share/inferna-ring"
  sudo install -d "$share_dir"
  sudo install -m 644 "$work/ring.frag" "$share_dir/ring.frag"

  gcc -O3 -Wall -Wextra \
    -DDEFAULT_SHADER_PATH="\"$share_dir/ring.frag\"" \
    "$work/main.c" -o "$work/inferna-ring" \
    -lEGL -lGLESv2 -lz -lm
  sudo install -m 755 "$work/inferna-ring" "$RING_BIN"
  rm -rf "$work"
  log "built $RING_BIN (also used as the live 3D ring renderer, not just for boot frames)"
}

build_plymouth_theme() {
  dnf_install ImageMagick mesa-dri-drivers

  local work
  work="$(mktemp -d)"
  pushd "$work" >/dev/null

  mkdir -p frames
  export LIBGL_ALWAYS_SOFTWARE=1 GALLIUM_DRIVER=llvmpipe EGL_PLATFORM=surfaceless
  "$RING_BIN" --png-seq frames --size 320 --frames 72 --yaw 0 --pitch -12

  magick -size 260x3 xc:"#2a1b16" PNG32:bar-track.png
  magick -size 3x260 gradient:"#b82412-#ff622e" \
    \( -size 3x130 gradient:"#ff622e-#f2a949" \) -gravity South -compose Over -composite \
    -rotate 90 PNG32:bar-fill.png
  magick -size 260x32 xc:"#160f0d" \
    -fill none -stroke "#a83219" -strokewidth 1 \
    -draw "roundrectangle 0,0 259,31 4,4" \
    PNG32:dialog-box.png
  magick -size 8x8 xc:none -fill "#ff622e" -draw "circle 4,4 4,1" PNG32:bullet.png

  sudo install -d "$THEME_DIR"
  sudo install -m 644 frames/frame-*.png "$THEME_DIR/"
  sudo install -m 644 bar-track.png bar-fill.png dialog-box.png bullet.png "$THEME_DIR/"
  sudo install -m 644 "$THEME_SRC/inferna.script" "$THEME_DIR/inferna.script"
  sed "s|@themeDir@|$THEME_DIR|g" "$THEME_SRC/inferna.plymouth" \
    | sudo tee "$THEME_DIR/inferna.plymouth" >/dev/null

  popd >/dev/null
  rm -rf "$work"
}

enable_theme() {
  dnf_install plymouth plymouth-plugin-script

  sudo plymouth-set-default-theme -R inferna

  # Flicker-free native-resolution boot: KMS module + quiet boot params.
  detect_gpu_system
  local kms_module="i915"
  case "$DETECTED_GPU_VENDOR" in
    amd|hybrid-amd-nvidia) kms_module="amdgpu" ;;
    intel|hybrid-intel-nvidia) kms_module="i915" ;;
  esac
  if ! grep -q "^GRUB_CMDLINE_LINUX=.*splash" /etc/default/grub 2>/dev/null; then
    sudo grubby --update-kernel=ALL --args="quiet splash loglevel=3 rd.udev.log_level=3" 2>/dev/null || true
  fi
  if command -v dracut >/dev/null 2>&1; then
    grep -q "$kms_module" /etc/dracut.conf.d/inferna-plymouth.conf 2>/dev/null \
      || echo "add_drivers+=\" $kms_module \"" | sudo tee /etc/dracut.conf.d/inferna-plymouth.conf >/dev/null
    sudo dracut -f
  fi
}

run_once inferna-ring-binary build_inferna_ring
build_plymouth_theme
enable_theme
log "plymouth.sh done -- reboot to see the ring boot splash"
