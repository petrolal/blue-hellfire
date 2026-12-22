#!/usr/bin/env bash
# Fedora equivalent of nixos/modules/jupyter.nix. Reuses
# nixos/pkgs/inferna-jupyter/inferna-jupyter-ctl.py and its GNOME extension
# directly (plain Python/JS, not Nix-specific) -- only the venv bootstrap
# and systemd units are reimplemented for Fedora's package layout.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
# shellcheck source=../lib/common.sh
source lib/common.sh

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
: "${JUPYTER_PORT:=8888}"
: "${JUPYTER_NOTEBOOK_DIR:=~/Notebooks}"
: "${WITH_NVIDIA:=false}"
BIN_DIR="$HOME/.local/bin"
UNIT_DIR="$HOME/.config/systemd/user"

install_ctl() {
  dnf_install python3 python3-pip python3-virtualenv uv xdg-utils
  mkdir -p "$BIN_DIR"
  install -m 755 "$REPO_DIR/nixos/pkgs/inferna-jupyter/inferna-jupyter-ctl.py" "$BIN_DIR/inferna-jupyter-ctl"

  sudo tee /etc/inferna-jupyter.json >/dev/null <<EOF
{
  "host": "127.0.0.1",
  "port": $JUPYTER_PORT,
  "notebookDir": "$JUPYTER_NOTEBOOK_DIR",
  "openMode": "app",
  "service": "inferna-jupyter.service",
  "gpuService": "inferna-jupyter-gpu.service",
  "gpuSupported": $WITH_NVIDIA
}
EOF
}

install_server_script() {
  mkdir -p "$BIN_DIR"
  cat > "$BIN_DIR/inferna-jupyter-server" <<EOF
#!/usr/bin/env bash
set -euo pipefail

notebook_dir="\$(python3 - <<'PY'
import json, os
from pathlib import Path
raw = "~/Notebooks"
for p in (Path("/etc/inferna-jupyter.json"), Path.home() / ".config" / "inferna-jupyter" / "config.json"):
    try:
        if p.is_file():
            data = json.loads(p.read_text(encoding="utf-8"))
            if isinstance(data, dict) and data.get("notebookDir"):
                raw = str(data["notebookDir"])
    except Exception:
        pass
print(os.path.expandvars(os.path.expanduser(raw)))
PY
)"

state_dir="\${XDG_STATE_HOME:-\$HOME/.local/state}/inferna-jupyter"
data_dir="\${XDG_DATA_HOME:-\$HOME/.local/share}/inferna-jupyter"
jupyter_data="\${XDG_DATA_HOME:-\$HOME/.local/share}/jupyter"
venv="\$data_dir/venv"
token_file="\$state_dir/token"

mkdir -p "\$notebook_dir" "\$state_dir" "\$data_dir" "\$jupyter_data/kernels/inferna-python"

if [[ ! -s "\$token_file" ]]; then
  umask 077
  python3 -c 'import secrets; print(secrets.token_hex(24))' > "\$token_file"
fi
chmod 600 "\$token_file"
token="\$(tr -d '[:space:]' < "\$token_file")"

if [[ ! -x "\$venv/bin/python" ]]; then
  python3 -m venv "\$venv"
fi
"\$venv/bin/pip" install -q --upgrade pip jupyterlab ipykernel ipywidgets uv

# Dark theme + JetBrains Mono Nerd Font as the code font (matches jupyter.nix's
# overrides.json, applied declaratively there via labSettingsDir).
settings_dir="\$venv/share/jupyter/lab/settings"
mkdir -p "\$settings_dir"
cat > "\$settings_dir/overrides.json" <<'JSONEOF'
{
  "@jupyterlab/apputils-extension:themes": {
    "theme": "JupyterLab Dark",
    "theme-scrollbars": true,
    "overrides": {
      "code-font-family": "'JetBrainsMono Nerd Font', monospace"
    }
  }
}
JSONEOF

export VIRTUAL_ENV="\$venv"
export PATH="\$venv/bin:\$PATH"

"\$venv/bin/python" -m ipykernel install --user --name inferna-python \\
  --display-name "Python (Inferna venv)" >/dev/null

exec "\$venv/bin/jupyter-lab" \\
  --no-browser \\
  --ServerApp.ip=127.0.0.1 \\
  --ServerApp.port=$JUPYTER_PORT \\
  --ServerApp.port_retries=0 \\
  --ServerApp.root_dir="\$notebook_dir" \\
  --ServerApp.preferred_dir="\$notebook_dir" \\
  --IdentityProvider.token="\$token" \\
  --MultiKernelManager.default_kernel_name=inferna-python
EOF
  chmod 755 "$BIN_DIR/inferna-jupyter-server"
}

install_systemd_units() {
  mkdir -p "$UNIT_DIR"
  cat > "$UNIT_DIR/inferna-jupyter.service" <<EOF
[Unit]
Description=Inferna On-Demand JupyterLab Server
$([[ "$WITH_NVIDIA" == "true" ]] && echo "Conflicts=inferna-jupyter-gpu.service")

[Service]
Type=simple
ExecStart=$BIN_DIR/inferna-jupyter-server
Restart=on-failure
RestartSec=2
TimeoutStopSec=10
EOF

  if [[ "$WITH_NVIDIA" == "true" ]]; then
    cat > "$UNIT_DIR/inferna-jupyter-gpu.service" <<EOF
[Unit]
Description=Inferna On-Demand JupyterLab Server (NVIDIA GPU)
Conflicts=inferna-jupyter.service

[Service]
Type=simple
Environment=__NV_PRIME_RENDER_OFFLOAD=1
Environment=__NV_PRIME_RENDER_OFFLOAD_PROVIDER=NVIDIA-G0
Environment=__GLX_VENDOR_LIBRARY_NAME=nvidia
Environment=__VK_LAYER_NV_optimus=NVIDIA_only
ExecStart=$BIN_DIR/inferna-jupyter-server
Restart=on-failure
RestartSec=2
TimeoutStopSec=10
EOF
  fi

  systemctl --user daemon-reload
  # Intentionally not enabled -- strictly on-demand, same as NixOS's
  # wantedBy = [ ]; started via the jupyter@inferna widget or `inferna-jupyter-ctl open`.
}

install_desktop_item() {
  mkdir -p "$HOME/.local/share/applications"
  cat > "$HOME/.local/share/applications/inferna-jupyter.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=Inferna JupyterLab
Comment=Start on-demand local JupyterLab and open in a window
Exec=$BIN_DIR/inferna-jupyter-ctl open
Icon=$REPO_DIR/nixos/pkgs/inferna-jupyter/extension/inferna-jupyter-symbolic.svg
Terminal=false
Categories=Development;Science;IDE;
Keywords=jupyter;notebook;python;data;ml;
EOF
}

install_ctl
install_server_script
install_systemd_units
install_desktop_item
log "jupyter.sh done (GNOME widget installed by gnome.sh)"
