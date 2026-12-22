#!/usr/bin/env bash
# Fedora equivalent of nixos/modules/sdkman.nix.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
# shellcheck source=../lib/common.sh
source lib/common.sh

install_sdkman() {
  local sdkman_dir="${SDKMAN_DIR:-$HOME/.sdkman}"
  if [[ -f "$sdkman_dir/bin/sdkman-init.sh" ]]; then
    log "SDKMAN! already bootstrapped at $sdkman_dir"
  else
    curl -s "https://get.sdkman.io" | bash
  fi

  # Fish `sdk` support: install the fisher plugin manager if missing, then
  # the sdkman-for-fish plugin (reads the same ~/.sdkman state the official
  # bash/zsh init script manages, same idea as pkgs.fishPlugins.sdkman-for-fish).
  if ! fish -c 'functions -q fisher' 2>/dev/null; then
    fish -c 'curl -sL https://raw.githubusercontent.com/jorgebucaran/fisher/main/functions/fisher.fish | source && fisher install jorgebucaran/fisher'
  fi
  fish -c 'fisher list 2>/dev/null | grep -q sdkman-for-fish' \
    || fish -c 'fisher install reitzig/sdkman-for-fish' \
    || log "sdkman-for-fish fisher plugin install failed -- verify the plugin's GitHub path"
}

install_sdkman
log "sdkman.sh done"
