#!/usr/bin/env bash
# Fedora-shader equivalent of the `ring3d` fish alias on NixOS
# (`inferna-ring --kitty --size 420 --cols 36 --rows 18 --animate`) --
# builds inferna-ring (cached after the first run) against nixpkgs'
# EGL/GLESv2 headers so you can preview ring-fedora.frag live, animated,
# in any Kitty-graphics-protocol terminal (Ghostty included), without
# needing a Fedora install. Press any key or Ctrl+C to exit.
set -euo pipefail
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BIN_DIR="$HOME/.cache/inferna-ring-preview"
BIN="$BIN_DIR/inferna-ring"

if [[ ! -x "$BIN" ]]; then
  echo "==> building inferna-ring (first run only, cached at $BIN)" >&2
  mkdir -p "$BIN_DIR"
  GLVND_DEV=$(nix build --no-link --print-out-paths "nixpkgs#libglvnd^dev")
  GLVND_OUT=$(nix build --no-link --print-out-paths "nixpkgs#libglvnd")
  ZLIB_DEV=$(nix build --no-link --print-out-paths "nixpkgs#zlib^dev")
  ZLIB_OUT=$(nix build --no-link --print-out-paths "nixpkgs#zlib")
  nix shell nixpkgs#gcc --command gcc -O2 \
    "$REPO_DIR/nixos/pkgs/inferna-ring/main.c" -o "$BIN" \
    -I"$GLVND_DEV/include" -L"$GLVND_OUT/lib" -Wl,-rpath,"$GLVND_OUT/lib" \
    -I"$ZLIB_DEV/include" -L"$ZLIB_OUT/lib" -Wl,-rpath,"$ZLIB_OUT/lib" \
    -lEGL -lGLESv2 -lz -lm
fi

exec "$BIN" --kitty --shader "$REPO_DIR/fedora/assets/ring-fedora.frag" \
  --size 420 --cols 36 --rows 18 --animate "$@"
