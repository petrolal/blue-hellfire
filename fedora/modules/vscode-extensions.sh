#!/usr/bin/env bash
# Fedora equivalent of pkgs/inferna-vscode-extensions/default.nix. Calls the
# existing nixos/vscode-extensions/ext.sh unmodified (it's a plain bash
# utility, not Nix config) instead of reimplementing its copy logic.
#
# tarot-ide's user-extensions directory name isn't confirmed yet -- override
# with TAROT_EXTENSIONS_DIR once verified on a real install (check
# `tarot-ide --list-extensions` or look for a `~/.<name>/extensions` folder
# created after first launch). Defaults to the VS Code convention most
# Electron-based forks keep unless they explicitly rebrand it.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
# shellcheck source=../lib/common.sh
source lib/common.sh

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
: "${TAROT_EXTENSIONS_DIR:=$HOME/.vscode/extensions}"

install_vscode_extensions() {
  command -v node >/dev/null 2>&1 || dnf_install nodejs
  "$REPO_DIR/nixos/vscode-extensions/ext.sh" install all "$TAROT_EXTENSIONS_DIR"
}

install_vscode_extensions
log "vscode-extensions.sh done -> $TAROT_EXTENSIONS_DIR"
