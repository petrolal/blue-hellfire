#!/usr/bin/env bash
# Fedora equivalent of nixos/modules/package-updates.nix. Intentionally
# simpler than the NixOS version: there's no flake.lock to pin/commit, so
# this just periodically runs `dnf check-update` and notifies -- applying
# updates is still a manual, deliberate `sudo dnf upgrade`.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
# shellcheck source=../lib/common.sh
source lib/common.sh

UNIT_DIR="$HOME/.config/systemd/user"
: "${UPDATE_CHECK_CALENDAR:=weekly}"

install_update_timer() {
  dnf_install libnotify

  mkdir -p "$HOME/.local/bin"
  cat > "$HOME/.local/bin/inferna-check-updates" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
state_dir="${XDG_STATE_HOME:-$HOME/.local/state}/inferna"
mkdir -p "$state_dir"

dnf_opts=(--setopt="cachedir=$state_dir/dnf-cache")
if ! dnf check-update -q "${dnf_opts[@]}" >/dev/null 2>&1; then
  # dnf check-update exits 100 when updates are available (not an error).
  date -Is > "$state_dir/update-available"
  notify-send -a "Inferna" "Package updates ready" "Run 'sudo dnf upgrade' to apply." 2>/dev/null || true
else
  rm -f "$state_dir/update-available"
fi
EOF
  chmod 755 "$HOME/.local/bin/inferna-check-updates"

  mkdir -p "$UNIT_DIR"
  cat > "$UNIT_DIR/inferna-check-updates.service" <<EOF
[Unit]
Description=Inferna: check for Fedora package updates

[Service]
Type=oneshot
ExecStart=$HOME/.local/bin/inferna-check-updates
EOF

  cat > "$UNIT_DIR/inferna-check-updates.timer" <<EOF
[Unit]
Description=Inferna package-update check timer

[Timer]
OnCalendar=$UPDATE_CHECK_CALENDAR
Persistent=true
RandomizedDelaySec=30m

[Install]
WantedBy=timers.target
EOF

  systemctl --user daemon-reload
  systemctl --user enable --now inferna-check-updates.timer
}

install_update_timer
log "package-updates.sh done"
