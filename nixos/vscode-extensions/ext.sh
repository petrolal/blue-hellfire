#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"
DIST="$PWD/dist"

names() { for d in */; do [[ -f "$d/package.json" ]] && echo "${d%/}"; done; }
sel() { if [[ "${1:-all}" == all ]]; then names; else echo "$1"; fi; }
field() { python3 -c "import json,sys;print(json.load(open('$1/package.json'))['$2'])"; }

case "${1:-}" in
  list)
    for n in $(names); do echo "$n  $(field "$n" publisher).$(field "$n" name)@$(field "$n" version)"; done ;;
  new)
    n="${2:?usage: ext.sh new <name>}"; [[ -e "$n" ]] && { echo "$n exists"; exit 1; }
    mkdir -p "$n"
    cat > "$n/package.json" <<JSON
{
  "name": "$n",
  "displayName": "$n",
  "description": "",
  "publisher": "inferna",
  "version": "0.0.1",
  "license": "MIT",
  "engines": { "vscode": "^1.90.0" },
  "main": "./extension.js",
  "activationEvents": ["onStartupFinished"],
  "contributes": {}
}
JSON
    cat > "$n/extension.js" <<'JS'
const vscode = require('vscode');
function activate(context) {}
function deactivate() {}
module.exports = {activate, deactivate};
JS
    printf '*.vsix\nnode_modules/\n' > "$n/.gitignore"
    printf '# %s\n' "$n" > "$n/README.md"
    echo "created $n" ;;
  package)
    mkdir -p "$DIST"
    for n in $(sel "${2:-all}"); do
      (cd "$n" && npx --yes @vscode/vsce package --no-dependencies --skip-license --allow-missing-repository -o "$DIST/$n-$(field . version).vsix")
    done ;;
  install)
    target="${3:-$HOME/.vscode/extensions}"
    for n in $(sel "${2:-all}"); do
      dest="$target/$(field "$n" publisher).$(field "$n" name)-$(field "$n" version)"
      mkdir -p "$dest"; cp -r "$n"/. "$dest"/; echo "installed $dest"
    done ;;
  *) sed -n 1,200p README.md | sed -n '/## Workflow/,/## Nix/p'; exit 1 ;;
esac
