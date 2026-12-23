#!/usr/bin/env bash
# Install a dev toolchain into $HOME and wire it into Fish:
# pyenv + latest Python, SDKMAN, nvm + latest Node & npm.
#
#   ./scripts/20-dev-tools.sh          install, asking once before changing anything
#   ./scripts/20-dev-tools.sh --yes    install without asking
set -euo pipefail

repo="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/.." && pwd)"
pyenv_root="$HOME/.pyenv"
sdkman_dir="$HOME/.sdkman"
nvm_dir="$HOME/.nvm"
fish_file="$HOME/.config/fish/conf.d/inferna-dev-tools.fish"

# pyenv's suggested Fedora build environment, plus zip/unzip for SDKMAN.
build_deps=(make gcc patch zlib-ng-compat-devel bzip2 bzip2-devel readline-devel sqlite sqlite-devel
  openssl-devel tk-devel libffi-devel xz-devel libuuid-devel gdbm-libs libnsl2 zip unzip)

if [[ "${1:-}" != "--yes" ]]; then
  cat <<EOF
Dev tools installer — everything goes under your home folder:
  - pyenv + latest stable Python 3  -> ~/.pyenv/ (set as pyenv global)
  - SDKMAN (the 'sdk' tool only)    -> ~/.sdkman/
  - nvm + latest Node & npm         -> ~/.nvm/ (set as nvm default)
  - Fish integration                -> ~/.config/fish/conf.d/inferna-dev-tools.fish

If any Python build packages are missing, this runs 'sudo dnf install' once for them.
EOF
  read -r -p "Install dev tools? [y/N] " answer || answer=""
  [[ "$answer" == [yY]* ]] || { echo "Skipped dev tools."; exit 0; }
fi

for cmd in curl git; do
  command -v "$cmd" >/dev/null 2>&1 || { echo "dev-tools: '$cmd' is required but not installed." >&2; exit 1; }
done

echo "Checking build dependencies..."
if command -v rpm >/dev/null 2>&1; then
  missing=()
  for pkg in "${build_deps[@]}"; do
    rpm -q --whatprovides "$pkg" >/dev/null 2>&1 || missing+=("$pkg")
  done
  if ((${#missing[@]})); then
    echo "  Missing: ${missing[*]}"
    echo "  Installing them with sudo dnf (the only step that needs root)..."
    sudo dnf install -y "${missing[@]}"
  else
    echo "  All present."
  fi
else
  echo "  rpm not found; skipping the check. Python builds may fail without dev headers." >&2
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

echo "Installing SDKMAN..."
if [[ -d "$sdkman_dir" ]]; then
  echo "  SDKMAN already installed at $sdkman_dir"
else
  curl -fsSL "https://get.sdkman.io?rcupdate=false" | bash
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

echo "Linking Fish integration..."
mkdir -p "$(dirname "$fish_file")"
[[ -e "$fish_file" && ! -L "$fish_file" ]] && mv "$fish_file" "$fish_file.bak"
ln -sfn "$repo/fish/conf.d/inferna-dev-tools.fish" "$fish_file"
echo "  linked $fish_file"

echo "Dev tools ready. Open a new Fish shell to pick them up."
