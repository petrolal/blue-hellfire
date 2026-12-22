#!/usr/bin/env bash
# Shared helpers for every fedora/modules/*.sh script: logging, package
# install wrappers (dnf/COPR/RPM Fusion/Flatpak), GitHub-release downloads,
# and idempotency markers. Source this, don't execute it directly.
#
#   source "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"

export STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/inferna"
mkdir -p "$STATE_DIR"

log()  { printf '\033[1;33m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;31m!!\033[0m %s\n' "$*" >&2; }
die()  { warn "$*"; exit 1; }

# marker_done <name>                -- true if `mark_done <name>` ran before
# mark_done <name>                  -- record that a one-time step finished
marker_done() { [[ -f "$STATE_DIR/fedora-$1.done" ]]; }
mark_done()   { date -Is > "$STATE_DIR/fedora-$1.done"; }

# run_once <name> <cmd...>          -- run cmd only if marker_done <name> is false
run_once() {
  local name="$1"
  shift
  if marker_done "$name"; then
    log "skip: $name already done"
    return 0
  fi
  "$@"
  mark_done "$name"
}

dnf_install() {
  [[ $# -eq 0 ]] && return 0
  log "dnf install: $*"
  sudo dnf install -y "$@"
}

copr_enable() {
  local repo="$1"
  run_once "copr-${repo//\//-}" sudo dnf copr enable -y "$repo"
}

rpmfusion_enable() {
  run_once rpmfusion-free sudo dnf install -y \
    "https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$(rpm -E %fedora).noarch.rpm"
  run_once rpmfusion-nonfree sudo dnf install -y \
    "https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-$(rpm -E %fedora).noarch.rpm"
}

flathub_enable() {
  run_once flathub sudo flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
}

flatpak_install() {
  [[ $# -eq 0 ]] && return 0
  flathub_enable
  log "flatpak install: $*"
  flatpak install -y --noninteractive flathub "$@"
}

# add_dnf_repo <name> <repo-url-or-.repo-url>
add_dnf_repo() {
  local name="$1" url="$2"
  run_once "repo-$name" sudo dnf config-manager addrepo --from-repofile="$url"
}

# gh_api <path> -- authenticated (if GITHUB_TOKEN is set) GitHub API GET
gh_api() {
  local auth=()
  [[ -n "${GITHUB_TOKEN:-}" ]] && auth=(-H "Authorization: token $GITHUB_TOKEN")
  curl -fsSL "${auth[@]}" "https://api.github.com/$1"
}

# gh_release_asset <owner/repo> <grep-pattern> [tag]
# Prints the browser_download_url of the first release asset whose filename
# matches the extended-regex pattern (e.g. '\.x86_64\.rpm$').
gh_release_asset() {
  local repo="$1" pattern="$2" tag="${3:-latest}"
  local endpoint="repos/$repo/releases/latest"
  [[ "$tag" != "latest" ]] && endpoint="repos/$repo/releases/tags/$tag"
  gh_api "$endpoint" | python3 -c "
import json, re, sys
data = json.load(sys.stdin)
pattern = re.compile(sys.argv[1])
for asset in data.get('assets', []):
    if pattern.search(asset['name']):
        print(asset['browser_download_url'])
        break
" "$pattern"
}

# gh_release_rpm <owner/repo> <grep-pattern> [tag]
# Downloads and installs the matching .rpm asset from a GitHub release
# (same idea as pkgs/anthropic-cli/default.nix's fetchurl, but at install
# time instead of build time -- used for tarot-ide, claude-desktop, etc.)
gh_release_rpm() {
  local repo="$1" pattern="$2" tag="${3:-latest}"
  local url
  url="$(gh_release_asset "$repo" "$pattern" "$tag")"
  [[ -n "$url" ]] || die "gh_release_rpm: no asset matching '$pattern' found in $repo@$tag"
  log "installing $url"
  sudo dnf install -y "$url"
}

# gh_release_download <owner/repo> <grep-pattern> <dest-file> [tag]
gh_release_download() {
  local repo="$1" pattern="$2" dest="$3" tag="${4:-latest}"
  local url
  url="$(gh_release_asset "$repo" "$pattern" "$tag")"
  [[ -n "$url" ]] || die "gh_release_download: no asset matching '$pattern' found in $repo@$tag"
  log "downloading $url -> $dest"
  curl -fsSL "$url" -o "$dest"
}

confirm() {
  [[ "${ASSUME_YES:-false}" == "true" ]] && return 0
  local answer=""
  read -r -p "${1:-Continue?} [y/N] " answer || answer=""
  [[ "$answer" == [yY]* ]]
}

# Exported so `run_once <name> bash -c '... gh_release_asset ...'`-style
# nested-shell one-liners (used by a few modules) can still see these.
export -f log warn die marker_done mark_done run_once dnf_install \
  copr_enable rpmfusion_enable flathub_enable flatpak_install add_dnf_repo \
  gh_api gh_release_asset gh_release_rpm gh_release_download confirm
