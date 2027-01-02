# Sourced by install.sh. Expects $backup to be set (created lazily on first backup).

save() {
  local dest="$1" rel="${1#"$HOME"/}"
  [[ -e "$dest" || -L "$dest" ]] || return 0
  [[ ! -e "$backup/$rel" && ! -L "$backup/$rel" ]] || return 0
  mkdir -p "$backup/$(dirname "$rel")"
  cp -a "$dest" "$backup/$rel"
  backed_up=1
}

place() {
  local src="$1" dest="$2"
  if [[ -L "$dest" && "$(readlink -f "$dest" 2>/dev/null || true)" == "$(readlink -f "$src" 2>/dev/null || true)" ]]; then
    return 0
  fi
  save "$dest"
  rm -rf -- "$dest"
  mkdir -p "$(dirname "$dest")"
  ln -sfn "$src" "$dest"
}
