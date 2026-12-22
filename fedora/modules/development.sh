#!/usr/bin/env bash
# Fedora equivalent of nixos/modules/development.nix. The Nix version pins
# per-project JDK/Node/Go/Python via shell.nix + direnv; Fedora has no Nix,
# so dev-init/jvm-init/etc. here write a project-local .mise.toml instead
# (mise is https://mise.jdx.dev -- a single static binary, no daemon),
# still auto-loaded by direnv on `cd` (fish hook added in fish/config.fish).
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
# shellcheck source=../lib/common.sh
source lib/common.sh

BIN_DIR="$HOME/.local/bin"
mkdir -p "$BIN_DIR"

install_base_tools() {
  # gradle has no Fedora package -- Gradle projects should use their own
  # ./gradlew wrapper (the standard, recommended practice) instead of a
  # system-wide gradle; java-latest-openjdk-devel is the system default JDK
  # (pin exact per-project versions with jvm-init/mise, not a dnf java-NN-openjdk
  # package -- Fedora drops older ones regularly).
  dnf_install direnv gnupg2 pinentry-gnome3 maven java-latest-openjdk-devel tomcat lombok

  # Installing pinentry-gnome3 doesn't make gpg-agent use it by itself --
  # point it there explicitly (matches programs.gnupg.agent.pinentryPackage
  # in development.nix).
  mkdir -p "$HOME/.gnupg"
  if ! grep -q '^pinentry-program' "$HOME/.gnupg/gpg-agent.conf" 2>/dev/null; then
    echo "pinentry-program $(command -v pinentry-gnome3)" >> "$HOME/.gnupg/gpg-agent.conf"
    gpgconf --reload gpg-agent 2>/dev/null || true
  fi

  if ! command -v mise >/dev/null 2>&1; then
    curl -fsSL https://mise.run | sh
  fi
}

# GitHub-release-only CLI tools with no Fedora package (nixos/modules/
# packages.nix's nvimTools/languageTools entries that aren't in dnf).
install_release_binaries() {
  local dest="$BIN_DIR"
  run_once bin-grpcurl bash -c "curl -fsSL https://github.com/fullstorydev/grpcurl/releases/latest/download/grpcurl_\$(uname -s)_\$(uname -m).tar.gz | tar -xz -C '$dest' grpcurl"
  run_once bin-grpcui bash -c "curl -fsSL https://github.com/fullstorydev/grpcui/releases/latest/download/grpcui_\$(uname -s)_\$(uname -m).tar.gz | tar -xz -C '$dest' grpcui"
  run_once bin-osv-scanner bash -c "curl -fsSL -o '$dest/osv-scanner' https://github.com/google/osv-scanner/releases/latest/download/osv-scanner_linux_amd64 && chmod +x '$dest/osv-scanner'"
  run_once bin-tflint bash -c "curl -fsSL https://raw.githubusercontent.com/terraform-linters/tflint/master/install_linux.sh | bash -s -- -b '$dest'"
  run_once bin-trivy bash -c "curl -fsSL https://raw.githubusercontent.com/aquasecurity/trivy/main/contrib/install.sh | sh -s -- -b '$dest'"
  run_once bin-lazydocker bash -c "curl -fsSL https://raw.githubusercontent.com/jesseduffield/lazydocker/master/scripts/install_update_linux.sh | bash"
  run_once bin-stylua bash -c "curl -fsSL https://github.com/JohnnyMorganz/StyLua/releases/latest/download/stylua-linux-x86_64.zip -o /tmp/stylua.zip && unzip -o /tmp/stylua.zip -d '$dest' && rm /tmp/stylua.zip"
  run_once bin-yamlfmt bash -c "curl -fsSL https://github.com/google/yamlfmt/releases/latest/download/yamlfmt_linux_amd64.tar.gz | tar -xz -C '$dest' yamlfmt"
  run_once bin-sonar-scanner bash -c "curl -fsSL -o /tmp/sonar.zip https://binaries.sonarsource.com/Distribution/sonar-scanner-cli/sonar-scanner-cli-latest-linux-x64.zip && unzip -q -o /tmp/sonar.zip -d '$HOME/.local/share' && ln -sf '$HOME/.local/share'/sonar-scanner-*/bin/sonar-scanner '$dest/sonar-scanner' && rm /tmp/sonar.zip"
  run_once bin-mermaid-cli bash -c "npm install -g @mermaid-js/mermaid-cli"
  run_once bin-awscli2 bash -c "
    tmp=\$(mktemp -d)
    curl -fsSL 'https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip' -o \"\$tmp/awscliv2.zip\"
    unzip -q \"\$tmp/awscliv2.zip\" -d \"\$tmp\"
    sudo \"\$tmp/aws/install\" --update
    rm -rf \"\$tmp\"
  "
  run_once bin-aws-sam-cli bash -c "pip3 install --user aws-sam-cli"
  run_once bin-glslls bash -c "npm install -g glsl-language-server"

  # pnpm ships via Node's own corepack (already installed with nodejs), not
  # a separate dnf/npm package.
  run_once bin-pnpm bash -c "corepack enable pnpm && corepack prepare pnpm@latest --activate"

  # GraalVM CE: available as a mise java backend, same mechanism as
  # jvm-init/dev-init -- not a dnf package. Non-fatal: mise's exact version
  # string drifts upstream, same caution as gaming.sh's xpadneo COPR lookup.
  run_once bin-graalvm mise install java@graalvm-community-21 2>/dev/null \
    || log "GraalVM CE: run 'mise install java@graalvm-community-21' (or a newer version) manually -- check 'mise ls-remote java' for current names"

  # nixd (Nix language server, for editing nixos/*.nix from here too). It's
  # only ever distributed via nixpkgs itself -- no Fedora package and no
  # standalone release binary -- so it needs the Nix package manager
  # present; doesn't make sense to install all of Nix just for this.
  if command -v nix >/dev/null 2>&1; then
    run_once bin-nixd nix profile install nixpkgs#nixd
  else
    log "nixd: skipped (needs the Nix package manager, which isn't installed here -- install it yourself first if you want nixd)"
  fi
}

install_hashicorp_repo() {
  run_once hashicorp-repo bash -c '
    sudo dnf config-manager addrepo --from-repofile=https://rpm.releases.hashicorp.com/fedora/hashicorp.repo'
  dnf_install terraform terraform-ls
}

install_gcloud_repo() {
  if ! marker_done gcloud-repo; then
    sudo tee /etc/yum.repos.d/google-cloud-sdk.repo >/dev/null <<'EOF'
[google-cloud-cli]
name=Google Cloud CLI
baseurl=https://packages.cloud.google.com/yum/repos/cloud-sdk-el8-x86_64
enabled=1
gpgcheck=1
repo_gpgcheck=0
gpgkey=https://packages.cloud.google.com/yum/doc/rpm-package-key.gpg
EOF
    mark_done gcloud-repo
  fi
  dnf_install google-cloud-cli
}

# mkLangInit <name> <mise-tool> <label> <default-version>
mk_lang_init() {
  local name="$1" tool="$2" label="$3" default="$4"
  cat > "$BIN_DIR/$name" <<EOF
#!/usr/bin/env bash
set -eu
version="\${1:-$default}"
for f in .mise.toml .envrc; do
  if [[ -e "\$f" ]]; then
    echo "$name: \$f already exists, refusing to overwrite" >&2
    exit 1
  fi
done
printf '[tools]\n$tool = "%s"\n' "\$version" > .mise.toml
printf 'use mise\n' > .envrc
direnv allow .
echo "$name: $label \$version environment created; it loads on cd."
EOF
  chmod +x "$BIN_DIR/$name"
}

install_dev_init() {
  mk_lang_init jvm-init java JDK 21
  mk_lang_init node-init node Node.js 24
  mk_lang_init go-init go Go 1.26
  mk_lang_init python-init python Python 3.13

  cat > "$BIN_DIR/dev-init" <<'EOF'
#!/usr/bin/env bash
set -eu
declare -A defaults=( [java]=21 [node]=24 [go]=1.26 [python]=3.13 )
langs="${*:-${!defaults[*]}}"
for f in .mise.toml .envrc; do
  [[ -e "$f" ]] && { echo "dev-init: $f already exists, refusing to overwrite" >&2; exit 1; }
done
{
  echo "[tools]"
  for l in $langs; do
    [[ -n "${defaults[$l]:-}" ]] || { echo "dev-init: unknown language '$l' (available: ${!defaults[*]})" >&2; exit 1; }
    printf '%s = "%s"\n' "$l" "${defaults[$l]}"
  done
} > .mise.toml
printf 'use mise\n' > .envrc
direnv allow .
echo "dev-init: environment with $langs created; it loads on cd."
EOF
  chmod +x "$BIN_DIR/dev-init"
}

install_base_tools
install_release_binaries
install_hashicorp_repo
install_gcloud_repo
install_dev_init
log "development.sh done"
