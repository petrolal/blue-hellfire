#!/usr/bin/env bash
# Fedora equivalent of the pinned/custom apps in nixos/modules/packages.nix
# (tarot-ide, claude-desktop, anthropic-cli, bruno). All four turned out to
# publish ready-to-install .rpm release assets directly on GitHub, so this
# is a thin wrapper around lib/common.sh's gh_release_rpm instead of
# bespoke build logic per app.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
# shellcheck source=../lib/common.sh
source lib/common.sh

install_tarot_ide() {
  # Published per-release as tarot-<ver>-<build>.el8.x86_64.rpm
  run_once tarot-ide gh_release_rpm petrolal/tarot-ide '\.el8\.x86_64\.rpm$'
}

install_claude_desktop() {
  # aaddrick/claude-desktop-debian publishes both .rpm and .AppImage; the
  # unofficial "claude-desktop-unofficial-*" rpm is the actively maintained one.
  run_once claude-desktop gh_release_rpm aaddrick/claude-desktop-debian \
    '^claude-desktop-unofficial-.*\.x86_64\.rpm$'
}

install_anthropic_cli() {
  # Mirrors pkgs/anthropic-cli/default.nix: fetch the official release
  # tarball and install the `ant` binary + completions.
  run_once anthropic-cli bash -c '
    tmp="$(mktemp -d)"
    url="$(gh_release_asset anthropics/anthropic-cli "linux_amd64\\.tar\\.gz$")"
    [[ -n "$url" ]] || { echo "anthropic-cli: no linux_amd64 release asset found" >&2; exit 1; }
    curl -fsSL "$url" | tar -xz -C "$tmp"
    sudo install -Dm755 "$tmp/ant" /usr/local/bin/ant
    mkdir -p "$HOME/.local/share/fish/vendor_completions.d"
    [[ -f "$tmp/completions/ant.fish" ]] && cp "$tmp/completions/ant.fish" "$HOME/.local/share/fish/vendor_completions.d/"
    rm -rf "$tmp"
  '
}

install_claude_code() {
  run_once claude-code bash -c 'curl -fsSL https://claude.ai/install.sh | bash'
}

install_bruno() {
  run_once bruno gh_release_rpm usebruno/bruno '\.x86_64\.rpm$'
}

install_tarot_ide
install_claude_desktop
install_anthropic_cli
install_claude_code
install_bruno
log "custom-apps.sh done"
