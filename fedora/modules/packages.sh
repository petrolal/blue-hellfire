#!/usr/bin/env bash
# dnf/RPM-Fusion/Flatpak equivalent of nixos/modules/packages.nix.
# Package names verified against a live Fedora 45 container (see
# fedora/README.md's Docker smoke-test step) -- re-verify after a Fedora
# version bump, package names/splits churn (e.g. wget -> wget2-wget,
# zlib-devel -> zlib-ng-compat-devel happened between F4x releases).
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
# shellcheck source=../lib/common.sh
source lib/common.sh

: "${WITH_DEV_EXTRAS:=true}"
: "${WITH_CREATIVE3D:=true}"
: "${WITH_DAILY_APPS:=true}"

BIN_DIR="$HOME/.local/bin"

# starship and yazi have no Fedora package -- official install methods.
install_rust_clis() {
  mkdir -p "$BIN_DIR"
  if ! command -v starship >/dev/null 2>&1; then
    curl -fsSL https://starship.rs/install.sh | sh -s -- --yes --bin-dir "$BIN_DIR"
  fi
  if ! command -v yazi >/dev/null 2>&1; then
    run_once yazi-binary bash -c "
      tmp=\$(mktemp -d)
      curl -fsSL -o \"\$tmp/yazi.zip\" https://github.com/sxyazi/yazi/releases/latest/download/yazi-x86_64-unknown-linux-gnu.zip
      unzip -q -o \"\$tmp/yazi.zip\" -d \"\$tmp\"
      install -m 755 \"\$tmp\"/yazi-*/yazi \"\$tmp\"/yazi-*/ya '$BIN_DIR'
      rm -rf \"\$tmp\"
    "
  fi
}

install_packages() {
  rpmfusion_enable

  # Always installed -- core Inferna rice/CLI experience (systemTools + mediaTools).
  # wget is now wget2-wget (package split in recent Fedora); starship and
  # yazi aren't in Fedora's repos at all -- installed via install_rust_clis().
  dnf_install \
    git pciutils htop btop eza bat zoxide cava fastfetch \
    curl wget2-wget zip unzip which less rlwrap wl-clipboard fzf \
    mpv mangohud fuse fuse-libs
  install_rust_clis

  if [[ "$WITH_DEV_EXTRAS" == "true" ]]; then
    # buildTools
    dnf_install gcc gcc-c++ make cmake ninja-build pkgconf-pkg-config gdb \
      glibc-devel libstdc++-devel mesa-libGL-devel libsecret-devel krb5-devel

    # devTools (emacs/neovim from Fedora repos; tarot-ide/claude-code/
    # claude-desktop/anthropic-cli/bruno handled by custom-apps.sh)
    dnf_install emacs neovim

    # searchTools
    dnf_install ripgrep fd-find

    # nvimTools -- most from dnf; a few have no Fedora package (see comments).
    # java-latest-openjdk is the system default JDK; pin an exact per-project
    # version (21, etc.) with `jvm-init` (mise) instead of a dnf java-NN-openjdk
    # package -- Fedora regularly drops older java-NN-openjdk packages.
    dnf_install java-latest-openjdk-devel jq lazygit shellcheck
    # terraform/terraform-ls need HashiCorp's repo, added by development.sh's
    # install_hashicorp_repo (which also installs them) -- not here, since
    # that repo doesn't exist yet when packages.sh runs.
    # grpcurl, grpcui, osv-scanner, tflint, trivy, lazydocker, stylua,
    # yamlfmt, sonar-scanner-cli: no Fedora package -- fetched as GitHub
    # release binaries by development.sh's dev_tool_binaries().

    # nvimRuntimes
    dnf_install nodejs python3 python3-pip golang

    # languageTools (shaderc -> libshaderc-devel, pandoc -> pandoc-cli: both
    # renamed on Fedora)
    dnf_install glslang libshaderc-devel shellcheck protobuf-compiler postgresql pandoc-cli
    # mermaid-cli (npm), google-cloud-sdk (Google's own repo), terraform-ls
    # (HashiCorp repo): see development.sh.
  fi

  if [[ "$WITH_CREATIVE3D" == "true" ]]; then
    dnf_install blender gimp krita inkscape qt-creator \
      qt6-qtdeclarative qt6-qtquick3d qt6-qtquicktimeline qt6-qtshadertools f3d
    flatpak_install net.blockbench.Blockbench net.meshlab.MeshLab \
      com.github.PintaProject.Pinta
  fi

  if [[ "$WITH_DAILY_APPS" == "true" ]]; then
    dnf_install telegram-desktop
    flatpak_install org.shotcut.Shotcut com.spotify.Client

    # Google Chrome: official repo, not in Fedora/RPM Fusion.
    if ! marker_done google-chrome-repo; then
      sudo tee /etc/yum.repos.d/google-chrome.repo >/dev/null <<'EOF'
[google-chrome]
name=google-chrome
baseurl=https://dl.google.com/linux/chrome/rpm/stable/x86_64
enabled=1
gpgcheck=1
gpgkey=https://dl.google.com/linux/linux_signing_key.pub
EOF
      mark_done google-chrome-repo
    fi
    dnf_install google-chrome-stable
  fi

  # fastfetch's dashboard.py and the Inferna GNOME helpers are plain Python/
  # bash, already covered by install.sh -- no extra package needed here.
}

install_packages
log "packages.sh done"
