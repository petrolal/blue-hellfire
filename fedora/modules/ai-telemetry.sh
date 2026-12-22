#!/usr/bin/env bash
# Fedora equivalent of the ai-telemetry half of nixos/modules/gnome.nix.
# Reuses nixos/pkgs/inferna-ai-telemetry/inferna-ai-usage.py and its GNOME
# extension directly (plain Python/JS). The GNOME extension itself is
# installed by gnome.sh; this just installs the CLI the widget shells out to.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
# shellcheck source=../lib/common.sh
source lib/common.sh

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
BIN_DIR="$HOME/.local/bin"

install_ai_usage_cli() {
  dnf_install python3 libsecret
  mkdir -p "$BIN_DIR"
  install -m 755 "$REPO_DIR/nixos/pkgs/inferna-ai-telemetry/inferna-ai-usage.py" \
    "$BIN_DIR/inferna-ai-usage"
}

install_ai_usage_cli
log "ai-telemetry.sh done (GNOME widget installed by gnome.sh)"
