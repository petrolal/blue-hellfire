#!/usr/bin/env bash
# Install the IDEs category: the Eclipse Installer (Oomph) and, by default,
# Spring Tool Suite (STS, "Spring Tools for Eclipse") — both into the same
# directory, ~/.local/share/, next to each other. To add another IDE to this
# category, follow the same shape: resolve its newest release, install it
# under $apps_dir, symlink it into $bin_dir, give it a desktop entry.
#
# Neither current member publishes a stable "latest" URL, so each is resolved
# at run time:
#   - Eclipse Installer: download.eclipse.org/oomph/epp/<YYYY-0{3,6,9}|12>/R/,
#     walking back a release train (quarter) at a time until the mirror has one.
#   - STS: scraped off https://spring.io/tools, the vendor's own download page.
#
#   ./scripts/50-ides.sh          install, asking once before changing anything
#   ./scripts/50-ides.sh --yes    install without asking
set -euo pipefail

apps_dir="$HOME/.local/share"
bin_dir="$HOME/.local/bin"
desktop_dir="$HOME/.local/share/applications"

eclipse_dir="$apps_dir/eclipse-installer"
eclipse_base_url="https://download.eclipse.org/oomph/epp"

sts_dir="$apps_dir/spring-tool-suite"
sts_page="https://spring.io/tools"

if [[ "${1:-}" != "--yes" ]]; then
  cat <<EOF
IDEs installer — installs the newest release of both, no sudo, nothing outside \$HOME:
  - Eclipse Installer (JRE bundled, linux64) -> ~/.local/share/eclipse-installer/
  - Spring Tool Suite (linux, x86_64)          -> ~/.local/share/spring-tool-suite/
  - ~/.local/bin/{eclipse-installer,spring-tool-suite} (symlinks)
  - GNOME app entries                          -> ~/.local/share/applications/
EOF
  read -r -p "Install the Eclipse Installer and Spring Tool Suite? [y/N] " answer || answer=""
  [[ "$answer" == [yY]* ]] || { echo "Skipped the IDEs installer."; exit 0; }
fi

for cmd in curl tar; do
  command -v "$cmd" >/dev/null 2>&1 || { echo "ides: '$cmd' is required but not installed." >&2; exit 1; }
done

# $1 app name, $2 executable path, $3 icon path, $4 desktop file name
make_desktop_entry() {
  mkdir -p "$desktop_dir"
  cat >"$desktop_dir/$4" <<EOF
[Desktop Entry]
Type=Application
Name=$1
Exec=$2
Icon=$3
Categories=Development;IDE;
Terminal=false
EOF
}

echo "Resolving the newest Eclipse release train..."
year="$(date +%Y)"
month="$((10#$(date +%m)))"
# Release trains ship in March, June, September, December; start at the current
# quarter (already out by the time its month is underway) and step back until
# the mirror actually has it.
quarter=$(( (month - 1) / 3 * 3 + 3 ))
train=""
for _ in 1 2 3 4 5 6; do
  candidate="$(printf '%04d-%02d' "$year" "$quarter")"
  if curl -fsSI -o /dev/null "$eclipse_base_url/$candidate/R/eclipse-inst-jre-linux64.tar.gz"; then
    train="$candidate"
    break
  fi
  quarter=$((quarter - 3))
  if ((quarter <= 0)); then
    quarter=$((quarter + 12))
    year=$((year - 1))
  fi
done
[[ -n "$train" ]] || { echo "ides: couldn't find a published Eclipse release train." >&2; exit 1; }
echo "  Newest release train: $train"

if [[ -f "$eclipse_dir/.version" && "$(cat "$eclipse_dir/.version")" == "$train" ]]; then
  echo "Eclipse Installer $train already installed at $eclipse_dir"
else
  echo "Downloading Eclipse Installer $train..."
  tmp="$(mktemp -d)"
  trap 'rm -rf "$tmp"' EXIT
  curl -fsSL -o "$tmp/eclipse-inst.tar.gz" "$eclipse_base_url/$train/R/eclipse-inst-jre-linux64.tar.gz"
  rm -rf "$eclipse_dir"
  mkdir -p "$eclipse_dir"
  tar -xzf "$tmp/eclipse-inst.tar.gz" -C "$eclipse_dir" --strip-components=1
  echo "$train" >"$eclipse_dir/.version"
  rm -rf "$tmp"
  trap - EXIT
  echo "  installed to $eclipse_dir"
fi

mkdir -p "$bin_dir"
ln -sfn "$eclipse_dir/eclipse-inst" "$bin_dir/eclipse-installer"
make_desktop_entry "Eclipse Installer" "$eclipse_dir/eclipse-inst" "$eclipse_dir/icon.xpm" "eclipse-installer.desktop"

echo "Resolving the newest Spring Tool Suite release..."
sts_url="$(curl -fsSL "$sts_page" | grep -oE 'https://cdn\.spring\.io/spring-tools/release/dist/[^"'"'"'<> )]+linux\.gtk\.x86_64\.tar\.gz' | head -1)"
[[ -n "$sts_url" ]] || { echo "ides: couldn't find the Spring Tool Suite download on $sts_page." >&2; exit 1; }
sts_version="${sts_url#*/dist/}"
sts_version="${sts_version%%/*}"
echo "  Newest version: $sts_version"

if [[ -f "$sts_dir/.version" && "$(cat "$sts_dir/.version")" == "$sts_version" ]]; then
  echo "Spring Tool Suite $sts_version already installed at $sts_dir"
else
  echo "Downloading Spring Tool Suite $sts_version..."
  tmp="$(mktemp -d)"
  trap 'rm -rf "$tmp"' EXIT
  curl -fsSL -o "$tmp/sts.tar.gz" "$sts_url"
  rm -rf "$sts_dir"
  mkdir -p "$sts_dir"
  # Archive wraps everything in "./sts-<version>/"; strip both levels.
  tar -xzf "$tmp/sts.tar.gz" -C "$sts_dir" --strip-components=2
  echo "$sts_version" >"$sts_dir/.version"
  rm -rf "$tmp"
  trap - EXIT
  echo "  installed to $sts_dir"
fi

ln -sfn "$sts_dir/SpringToolsForEclipse" "$bin_dir/spring-tool-suite"
make_desktop_entry "Spring Tool Suite" "$sts_dir/SpringToolsForEclipse" "$sts_dir/icon.xpm" "spring-tool-suite.desktop"

command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database "$desktop_dir" >/dev/null 2>&1

echo "Ready: run 'eclipse-installer' or 'spring-tool-suite', or launch either from the app grid."
