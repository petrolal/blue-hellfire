{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.dotfiles.jupyter;
  nvidiaCfg = config.dotfiles.nvidia;
  username = config.dotfiles.username;

  resolvedNotebookDir =
    if cfg.notebookDir == "~" then
      "/home/${username}"
    else if lib.hasPrefix "~/" cfg.notebookDir then
      "/home/${username}/${lib.removePrefix "~/" cfg.notebookDir}"
    else
      cfg.notebookDir;

  labSettingsDir = pkgs.writeTextDir "overrides.json" (
    builtins.toJSON {
      "@jupyterlab/apputils-extension:themes" = {
        inherit (cfg) theme;
        theme-scrollbars = true;
        overrides = {
          code-font-family = "'JetBrainsMono Nerd Font', monospace";
        };
      };
    }
  );

  pyAttr = "python${builtins.replaceStrings [ "." ] [ "" ] cfg.python}";
  py = pkgs.${pyAttr};

  jupyterEnv = py.withPackages (
    ps: [
      ps.jupyterlab
      ps.ipykernel
      ps.ipywidgets
      ps.pip
    ]
  );

  infernaJupyter = pkgs.callPackage ../pkgs/inferna-jupyter {
    inferna-vscode-extensions = pkgs.callPackage ../pkgs/inferna-vscode-extensions { };
  };

  # Native shared libraries expected by common PyPI binary wheels
  # (numpy, scipy, pandas, matplotlib, scikit-learn, torch, etc.).
  wheelLibPath = lib.makeLibraryPath (
    with pkgs;
    [
      stdenv.cc.cc.lib
      zlib
      glib
      libGL
      libx11
      freetype
      fontconfig
      expat
      openssl
      curl
    ]
  );

  jupyterServer = pkgs.writeShellApplication {
    name = "inferna-jupyter-server";
    runtimeInputs = [
      jupyterEnv
      pkgs.uv
      pkgs.coreutils
      pkgs.gnugrep
    ];
    text = ''
      set -euo pipefail

      notebook_dir="$(${jupyterEnv}/bin/python - <<'PY'
import json
import os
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

      state_dir="''${XDG_STATE_HOME:-$HOME/.local/state}/inferna-jupyter"
      data_dir="''${XDG_DATA_HOME:-$HOME/.local/share}/inferna-jupyter"
      jupyter_data="''${XDG_DATA_HOME:-$HOME/.local/share}/jupyter"
      venv="$data_dir/venv"
      token_file="$state_dir/token"

      mkdir -p "$notebook_dir" "$state_dir" "$data_dir" "$jupyter_data/kernels/inferna-python"

      # Ensure persistent 0600 auth token for one-click localhost login.
      if [[ ! -s "$token_file" ]]; then
        umask 077
        ${jupyterEnv}/bin/python -c 'import secrets; print(secrets.token_hex(24))' > "$token_file"
      fi
      chmod 600 "$token_file"
      token="$(tr -d '[:space:]' < "$token_file")"

      # Bootstrap or refresh the writable default kernel venv.
      # Using --system-site-packages lets ipykernel/pip work offline on first launch
      # while `pip install` / `uv pip install` write cleanly into ~/.local/share.
      py_ver="${py.pythonVersion}"
      ver_stamp="$venv/.inferna-pyver"
      if [[ ! -x "$venv/bin/python" ]] || [[ ! -f "$ver_stamp" ]] || ! grep -qx "$py_ver" "$ver_stamp" 2>/dev/null; then
        ${jupyterEnv}/bin/python -m venv --system-site-packages --without-pip --clear "$venv"
        printf '%s\n' "$py_ver" > "$ver_stamp"
      elif ! grep -qx "home = ${jupyterEnv}/bin" "$venv/pyvenv.cfg" 2>/dev/null; then
        # Preserve installed user packages across routine NixOS rebuilds.
        ${jupyterEnv}/bin/python -m venv --system-site-packages --without-pip --upgrade "$venv"
      fi

      # Provide venv-bound pip wrappers so `!pip install` targets the writable venv.
      cat > "$venv/bin/pip" <<'EOF'
#!/usr/bin/env sh
exec "$(dirname "$0")/python" -m pip "$@"
EOF
      chmod 755 "$venv/bin/pip"
      cp -f "$venv/bin/pip" "$venv/bin/pip3"

      export VIRTUAL_ENV="$venv"
      export UV_PYTHON="$venv/bin/python"
      export UV_PYTHON_DOWNLOADS=never
      export PATH="$venv/bin:${pkgs.uv}/bin:$PATH"

      if [[ "''${INFERNA_JUPYTER_GPU:-0}" == "1" ]]; then
        export LD_LIBRARY_PATH="/run/opengl-driver/lib:/run/opengl-driver-32/lib:${wheelLibPath}''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
      else
        export LD_LIBRARY_PATH="${wheelLibPath}''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
      fi

      # Register/update the writable default kernelspec so notebooks always
      # inherit the venv, uv, and wheel library paths.
      ${jupyterEnv}/bin/python - "$venv" "$py_ver" "$jupyter_data/kernels/inferna-python/kernel.json" <<'PY'
import json
import os
import sys

venv, py_ver, out_path = sys.argv[1], sys.argv[2], sys.argv[3]
spec = {
    "argv": [
        os.path.join(venv, "bin", "python"),
        "-m",
        "ipykernel_launcher",
        "-f",
        "{connection_file}",
    ],
    "display_name": f"Python {py_ver} (Inferna venv)",
    "language": "python",
    "metadata": {"debugger": True},
    "env": {
        "VIRTUAL_ENV": venv,
        "UV_PYTHON": os.path.join(venv, "bin", "python"),
        "UV_PYTHON_DOWNLOADS": "never",
        "PATH": os.environ["PATH"],
        "LD_LIBRARY_PATH": os.environ.get("LD_LIBRARY_PATH", ""),
    },
}
with open(out_path, "w", encoding="utf-8") as fh:
    json.dump(spec, fh, indent=2)
PY

      exec ${jupyterEnv}/bin/jupyter-lab \
        --no-browser \
        --LabApp.app_settings_dir=${labSettingsDir} \
        --ServerApp.ip=127.0.0.1 \
        --ServerApp.port=${toString cfg.port} \
        --ServerApp.port_retries=0 \
        --ServerApp.root_dir="$notebook_dir" \
        --ServerApp.preferred_dir="$notebook_dir" \
        --IdentityProvider.token="$token" \
        --MultiKernelManager.default_kernel_name=inferna-python
    '';
  };

  jupyterDesktopItem = pkgs.makeDesktopItem {
    name = "inferna-jupyter";
    desktopName = "Inferna JupyterLab";
    comment = "Start on-demand local JupyterLab and open in a window";
    exec = "${infernaJupyter}/bin/inferna-jupyter-ctl open";
    icon = "${infernaJupyter}/share/gnome-shell/extensions/jupyter@inferna/inferna-jupyter-symbolic.svg";
    terminal = false;
    categories = [
      "Development"
      "Science"
      "IDE"
    ];
    keywords = [
      "jupyter"
      "notebook"
      "python"
      "data"
      "ml"
    ];
  };

  gpuServiceEnv = {
    INFERNA_JUPYTER_GPU = "1";
  }
  // lib.optionalAttrs nvidiaCfg.prime.enable {
    __NV_PRIME_RENDER_OFFLOAD = "1";
    __NV_PRIME_RENDER_OFFLOAD_PROVIDER = "NVIDIA-G0";
    __GLX_VENDOR_LIBRARY_NAME = "nvidia";
    __VK_LAYER_NV_optimus = "NVIDIA_only";
  };
in
{
  options.dotfiles.jupyter = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable on-demand JupyterLab user service and GNOME 51 top-bar widget.";
    };

    port = lib.mkOption {
      type = lib.types.port;
      default = 8888;
      description = "Localhost TCP port for JupyterLab.";
    };

    notebookDir = lib.mkOption {
      type = lib.types.str;
      default = "~/Notebooks";
      description = "Default root directory for Jupyter notebooks.";
    };

    openMode = lib.mkOption {
      type = lib.types.enum [
        "app"
        "tab"
      ];
      default = "app";
      description = "Default browser launch mode ('app' opens a standalone Chrome window, 'tab' uses xdg-open).";
    };

    python = lib.mkOption {
      type = lib.types.str;
      default = "3.13";
      description = "Nixpkgs Python major.minor version for JupyterLab and the default writable kernel venv.";
    };

    theme = lib.mkOption {
      type = lib.types.str;
      default = "JupyterLab Dark";
      description = "Default JupyterLab UI theme applied declaratively via overrides.json.";
    };
  };

  config = lib.mkIf cfg.enable {
    # Declaratively ensure the default notebooks directory exists in $HOME.
    systemd.tmpfiles.settings."10-inferna-jupyter".${resolvedNotebookDir}.d = {
      user = username;
      group = "users";
      mode = "0755";
    };

    environment.etc."inferna-jupyter.json".text = builtins.toJSON {
      host = "127.0.0.1";
      inherit (cfg) port notebookDir openMode;
      service = "inferna-jupyter.service";
      gpuService = "inferna-jupyter-gpu.service";
      gpuSupported = nvidiaCfg.enable;
    };

    environment.systemPackages = [
      infernaJupyter
      jupyterServer
      jupyterDesktopItem
      pkgs.uv
    ];

    # Keep JupyterLab strictly on-demand (never starts on boot/login).
    # Trigger from the GNOME top-bar widget (`jupyter@inferna`) or `inferna-jupyter-ctl open`.
    systemd.user.services.inferna-jupyter = {
      description = "Inferna On-Demand JupyterLab Server";
      wantedBy = [ ];
      unitConfig = lib.optionalAttrs nvidiaCfg.enable {
        Conflicts = [ "inferna-jupyter-gpu.service" ];
      };
      serviceConfig = {
        Type = "simple";
        ExecStart = "${jupyterServer}/bin/inferna-jupyter-server";
        Restart = "on-failure";
        RestartSec = 2;
        TimeoutStopSec = 10;
      };
    };

    systemd.user.services.inferna-jupyter-gpu = lib.mkIf nvidiaCfg.enable {
      description = "Inferna On-Demand JupyterLab Server (NVIDIA GPU)";
      wantedBy = [ ];
      unitConfig = {
        Conflicts = [ "inferna-jupyter.service" ];
      };
      environment = gpuServiceEnv;
      serviceConfig = {
        Type = "simple";
        ExecStart = "${jupyterServer}/bin/inferna-jupyter-server";
        Restart = "on-failure";
        RestartSec = 2;
        TimeoutStopSec = 10;
      };
    };
  };
}
