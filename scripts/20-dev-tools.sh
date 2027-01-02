#!/usr/bin/env bash
# Install a dev toolchain and wire it into Fish: pyenv + latest Python, SDKMAN + Java,
# nvm + latest Node & npm (all in $HOME), plus Terraform, Ansible and rootless Docker (dnf).
#
#   ./scripts/20-dev-tools.sh          install, asking once before changing anything
#   ./scripts/20-dev-tools.sh --yes    install without asking
set -euo pipefail

repo="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/.." && pwd)"
pyenv_root="$HOME/.pyenv"
sdkman_dir="$HOME/.sdkman"
nvm_dir="$HOME/.nvm"
fish_file="$HOME/.config/fish/conf.d/blue-hellfire-dev-tools.fish"
docker_env="$HOME/.config/environment.d/61-blue-hellfire-docker.conf"

# pyenv's suggested Fedora build environment, plus zip/unzip for SDKMAN.
build_deps=(make gcc patch zlib-ng-compat-devel bzip2 bzip2-devel readline-devel sqlite sqlite-devel
  openssl-devel tk-devel libffi-devel xz-devel libuuid-devel gdbm-libs libnsl2 zip unzip)
# Ansible from Fedora; Terraform and Docker CE from their vendors' repos below.
# Rootless Docker needs the rootless extras, uidmap (shadow-utils) and a user-mode network stack.
dev_packages=(ansible terraform docker-ce docker-ce-cli containerd.io docker-buildx-plugin
  docker-compose-plugin docker-ce-rootless-extras shadow-utils fuse-overlayfs slirp4netns)
declare -A vendor_repos=(
  [hashicorp]=https://rpm.releases.hashicorp.com/fedora/hashicorp.repo
  [docker-ce-stable]=https://download.docker.com/linux/fedora/docker-ce.repo
)

if [[ "${1:-}" != "--yes" ]]; then
  cat <<EOF
Dev tools installer:
  - pyenv + latest stable Python 3  -> ~/.pyenv/ (set as pyenv global)
  - SDKMAN + default Java           -> ~/.sdkman/ (all Java versions managed by SDKMAN)
  - nvm + latest Node & npm         -> ~/.nvm/ (set as nvm default)
  - Terraform                       -> sudo dnf, HashiCorp repo
  - Ansible                         -> sudo dnf, Fedora repo
  - Docker, rootless                -> sudo dnf, Docker CE repo; the daemon runs as you
                                       (no root daemon, no docker group)
  - Fish integration                -> ~/.config/fish/conf.d/blue-hellfire-dev-tools.fish

Uses sudo only to add the two vendor repos and install missing packages.
EOF
  read -r -p "Install dev tools? [y/N] " answer || answer=""
  [[ "$answer" == [yY]* ]] || { echo "Skipped dev tools."; exit 0; }
fi

for cmd in curl git; do
  command -v "$cmd" >/dev/null 2>&1 || { echo "dev-tools: '$cmd' is required but not installed." >&2; exit 1; }
done

command -v dnf >/dev/null 2>&1 || { echo "dev-tools: dnf not found; this script is Fedora-only." >&2; exit 1; }

echo "Checking system packages..."
missing=()
for pkg in "${build_deps[@]}" "${dev_packages[@]}"; do
  rpm -q --whatprovides "$pkg" >/dev/null 2>&1 || missing+=("$pkg")
done
if ((${#missing[@]})); then
  repo_ids="$(dnf repolist --all 2>/dev/null | awk '{print $1}')"
  for id in "${!vendor_repos[@]}"; do
    grep -qx -- "$id" <<<"$repo_ids" && continue
    echo "  Adding the $id repo..."
    dnf config-manager --help >/dev/null 2>&1 || sudo dnf install -y 'dnf-command(config-manager)'
    if dnf --version 2>/dev/null | grep -q dnf5; then
      sudo dnf config-manager addrepo --from-repofile="${vendor_repos[$id]}"
    else
      sudo dnf config-manager --add-repo "${vendor_repos[$id]}"
    fi
  done
  echo "  Installing: ${missing[*]}"
  sudo dnf install -y "${missing[@]}"
else
  echo "  All present."
fi

echo "Installing pyenv + latest Python..."
if [[ -d "$pyenv_root" ]]; then
  echo "  pyenv already installed at $pyenv_root"
else
  curl -fsSL https://pyenv.run | bash
fi
pyenv="$pyenv_root/bin/pyenv"
python_version="$("$pyenv" install --list | grep -E '^\s*3\.[0-9]+\.[0-9]+$' | tail -1 | tr -d '[:space:]')"
"$pyenv" install --skip-existing "$python_version"
"$pyenv" global "$python_version"
echo "  Python $python_version is the pyenv global"

echo "Installing SDKMAN + Java..."
if [[ -d "$sdkman_dir" ]]; then
  echo "  SDKMAN already installed at $sdkman_dir"
else
  curl -fsSL "https://get.sdkman.io?rcupdate=false" | bash
fi
if [[ -d "$sdkman_dir/candidates/java/current" ]]; then
  echo "  Java already installed via SDKMAN ($(basename "$(readlink -f "$sdkman_dir/candidates/java/current")"))"
else
  SDKMAN_DIR="$sdkman_dir" bash -c '
    source "$SDKMAN_DIR/bin/sdkman-init.sh"
    sdkman_auto_answer=true sdk install java
  '
fi

echo "Installing nvm + latest Node & npm..."
if [[ -s "$nvm_dir/nvm.sh" ]]; then
  echo "  nvm already installed at $nvm_dir"
else
  nvm_tag="$(curl -fsSLI -o /dev/null -w '%{url_effective}' https://github.com/nvm-sh/nvm/releases/latest)"
  nvm_tag="${nvm_tag##*/}"
  [[ "$nvm_tag" == v* ]] || { echo "dev-tools: couldn't resolve the latest nvm release." >&2; exit 1; }
  curl -fsSL "https://raw.githubusercontent.com/nvm-sh/nvm/$nvm_tag/install.sh" | PROFILE=/dev/null NVM_DIR="$nvm_dir" bash
fi
node_bin="$(NVM_DIR="$nvm_dir" bash -c '
  source "$NVM_DIR/nvm.sh"
  nvm install node --latest-npm >&2 && nvm alias default node >&2 && dirname "$(nvm which default)"
' | tail -1)"
[[ -x "$node_bin/node" ]] || { echo "dev-tools: couldn't locate the installed Node ($node_bin)." >&2; exit 1; }
echo "  Node $("$node_bin/node" --version), npm $("$node_bin/npm" --version) is the nvm default"

echo "Setting up rootless Docker..."
if systemctl --user is-enabled docker.service >/dev/null 2>&1; then
  echo "  rootless Docker already set up (systemctl --user status docker)"
elif ! systemctl --user show-environment >/dev/null 2>&1; then
  echo "  skipped: needs your systemd user session. From a terminal in your GNOME session, run:" >&2
  echo "    dockerd-rootless-setuptool.sh install && docker context use rootless" >&2
else
  # The root daemon would hold /var/run/docker.sock and stop the rootless setup.
  sudo systemctl disable --now docker.service docker.socket 2>/dev/null || true
  dockerd-rootless-setuptool.sh install
  docker context use rootless >/dev/null 2>&1 || true
fi
# For tools that ignore docker contexts (Testcontainers, IDEs started from GNOME); applies at next login.
mkdir -p "$(dirname "$docker_env")"
ln -sfn "$repo/environment.d/61-blue-hellfire-docker.conf" "$docker_env"
echo "  $(docker --version 2>/dev/null || echo 'docker not found'), $(terraform version 2>/dev/null | head -1), $(ansible --version 2>/dev/null | head -1)"

echo "Linking Fish integration..."
mkdir -p "$(dirname "$fish_file")"
[[ -e "$fish_file" && ! -L "$fish_file" ]] && mv "$fish_file" "$fish_file.bak"
ln -sfn "$repo/fish/conf.d/blue-hellfire-dev-tools.fish" "$fish_file"
echo "  linked $fish_file"

echo "Dev tools ready. Open a new Fish shell to pick them up."
