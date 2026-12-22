#!/usr/bin/env bash
# Renders a single static frame of ring-fedora.frag to a PNG, without needing
# a Fedora install -- builds inferna-ring's existing main.c against nixpkgs'
# EGL/GLESv2 headers and points --shader at the Fedora shader directly.
# Usage: ./preview-ring.sh [output.png]
set -euo pipefail
OUT="$(realpath -m "${1:-ring-preview.png}")"
cd "$(dirname "${BASH_SOURCE[0]}")"
REPO_DIR="$(cd ../.. && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

GLVND_DEV=$(nix build --no-link --print-out-paths "nixpkgs#libglvnd^dev")
GLVND_OUT=$(nix build --no-link --print-out-paths "nixpkgs#libglvnd")
ZLIB_DEV=$(nix build --no-link --print-out-paths "nixpkgs#zlib^dev")
ZLIB_OUT=$(nix build --no-link --print-out-paths "nixpkgs#zlib")

nix shell nixpkgs#gcc --command gcc -O2 "$REPO_DIR/nixos/pkgs/inferna-ring/main.c" -o "$WORK/inferna-ring" \
  -I"$GLVND_DEV/include" -L"$GLVND_OUT/lib" -I"$ZLIB_DEV/include" -L"$ZLIB_OUT/lib" \
  -lEGL -lGLESv2 -lz -lm

LD_LIBRARY_PATH="$GLVND_OUT/lib" "$WORK/inferna-ring" \
  --shader "$REPO_DIR/fedora/assets/ring-fedora.frag" \
  --size 512 --yaw 20 --pitch -14 --ppm "$WORK/preview.ppm"

nix shell nixpkgs#imagemagick --command magick "$WORK/preview.ppm" "$OUT"
echo "wrote $OUT"
