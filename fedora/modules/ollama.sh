#!/usr/bin/env bash
# Fedora equivalent of nixos/modules/ollama.nix. The official install
# script already auto-detects CUDA/ROCm (simpler than NixOS's explicit
# ollama/ollama-cuda/ollama-rocm package choice), and ships its own
# systemd unit, which this disables-by-default to match NixOS's
# "on-demand, not boot-enabled" behavior.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
# shellcheck source=../lib/common.sh
source lib/common.sh

install_ollama() {
  if ! command -v ollama >/dev/null 2>&1; then
    curl -fsSL https://ollama.com/install.sh | sh
  fi

  sudo systemctl disable --now ollama 2>/dev/null || true
  log "Ollama installed but not running -- start with: sudo systemctl start ollama"

  if ! marker_done ollama-models; then
    if confirm "Start ollama now and pull llama3.2 + nomic-embed-text?"; then
      sudo systemctl start ollama
      ollama pull llama3.2
      ollama pull nomic-embed-text
      sudo systemctl stop ollama
    fi
    mark_done ollama-models
  fi
}

install_ollama
log "ollama.sh done"
