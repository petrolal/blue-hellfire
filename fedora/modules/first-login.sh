#!/usr/bin/env bash
# Fedora equivalent of nixos/modules/first-login.nix: installs a systemd
# --user oneshot that runs ../install.sh --yes once on first graphical
# login (idempotent, same marker file install.sh itself writes).
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
# shellcheck source=../lib/common.sh
source lib/common.sh

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
UNIT_DIR="$HOME/.config/systemd/user"

install_first_login_unit() {
  dnf_install libnotify

  mkdir -p "$HOME/.local/bin"
  cat > "$HOME/.local/bin/inferna-first-login" <<EOF
#!/usr/bin/env bash
set -euo pipefail

state_dir="\${XDG_STATE_HOME:-\$HOME/.local/state}/inferna"
marker="\$state_dir/initialized"
mkdir -p "\$state_dir"

[[ -f "\$marker" ]] && exit 0
[[ -x "$REPO_DIR/install.sh" ]] || { echo "inferna-first-login: $REPO_DIR/install.sh not found" >&2; exit 0; }

# Wait briefly for the GNOME user D-Bus session to be ready (this runs right
# at graphical-session.target, which can race the session bus coming up).
for _ in \$(seq 1 15); do
  if [[ -n "\${DBUS_SESSION_BUS_ADDRESS:-}" ]] && dconf read / >/dev/null 2>&1 || [[ -S "\${XDG_RUNTIME_DIR:-/run/user/\$(id -u)}/bus" ]]; then
    if [[ -z "\${DBUS_SESSION_BUS_ADDRESS:-}" && -S "\${XDG_RUNTIME_DIR:-/run/user/\$(id -u)}/bus" ]]; then
      export DBUS_SESSION_BUS_ADDRESS="unix:path=\${XDG_RUNTIME_DIR:-/run/user/\$(id -u)}/bus"
    fi
    break
  fi
  sleep 1
done

"$REPO_DIR/install.sh" --yes

if [[ -n "\${DBUS_SESSION_BUS_ADDRESS:-}" ]]; then
  date -Is > "\$marker"
  notify-send -a "Inferna" "Inferna Rice ready" "GNOME theme, extensions, and dotfiles applied." 2>/dev/null || true
fi
EOF
  chmod 755 "$HOME/.local/bin/inferna-first-login"

  mkdir -p "$UNIT_DIR"
  cat > "$UNIT_DIR/inferna-first-login.service" <<EOF
[Unit]
Description=Inferna Dotfiles First-Login GNOME Setup
After=graphical-session.target
PartOf=graphical-session.target
ConditionPathExists=!%h/.local/state/inferna/initialized

[Service]
Type=oneshot
ExecStart=$HOME/.local/bin/inferna-first-login

[Install]
WantedBy=graphical-session.target
EOF

  systemctl --user daemon-reload
  systemctl --user enable inferna-first-login.service
}

install_first_login_unit
log "first-login.sh done"
