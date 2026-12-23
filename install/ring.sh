# Sourced by install.sh.

# Built inside the repo (gitignored) so ~/.local/bin gets a symlink like everything
# else, and the binary reads the shader straight from the repo.
echo "Building inferna-ring (live 3D GLSL Fedora ring, for Kitty-protocol terminals)..."
ring_bin="$here/ring/build/inferna-ring"
mkdir -p "$(dirname "$ring_bin")"
ring_build_log="$(mktemp)"
if command -v gcc >/dev/null 2>&1 && gcc -O3 -Wall -Wextra \
    -DDEFAULT_SHADER_PATH="\"$here/ring/ring-fedora.frag\"" \
    "$here/ring/main.c" -o "$ring_bin" \
    -lEGL -lGLESv2 -lz -lm >"$ring_build_log" 2>&1; then
  place "$ring_bin" "$HOME/.local/bin/inferna-ring"
  echo "  built $ring_bin -> ~/.local/bin/inferna-ring"
else
  echo "  skipped: couldn't compile inferna-ring (see $ring_build_log)." >&2
  echo "  Needs gcc + EGL/GLESv2 dev headers: run ./scripts/10-essentials.sh, or on Fedora:" >&2
  echo "    sudo dnf install gcc mesa-libEGL-devel libglvnd-devel libglvnd-gles libglvnd-egl zlib-ng-compat-devel mesa-libgbm-devel" >&2
  echo "  Everything else still works; this only skips the ring3d/startup animation." >&2
fi
