#!/usr/bin/env python3
"""Inferna JupyterLab controller CLI.

Used both by the GNOME 51 `jupyter@inferna` top-bar widget and interactively
from the terminal to start/stop/open the on-demand JupyterLab user service and
register per-project virtualenvs as Jupyter kernels.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import secrets
import shutil
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path
from typing import Any

SYSTEM_CONFIG_PATH = Path("/etc/inferna-jupyter.json")
USER_CONFIG_PATH = Path.home() / ".config" / "inferna-jupyter" / "config.json"


def default_config() -> dict[str, Any]:
    return {
        "host": "127.0.0.1",
        "port": 8888,
        "notebookDir": "~/Notebooks",
        "openMode": "app",
        "service": "inferna-jupyter.service",
        "gpuService": "inferna-jupyter-gpu.service",
        "gpuSupported": False,
    }


def load_config() -> dict[str, Any]:
    cfg = default_config()
    for path in (SYSTEM_CONFIG_PATH, USER_CONFIG_PATH):
        try:
            if path.is_file():
                data = json.loads(path.read_text(encoding="utf-8"))
                if isinstance(data, dict):
                    cfg.update(data)
        except Exception:
            pass

    raw_dir = str(cfg.get("notebookDir") or "~/Notebooks")
    cfg["notebookDir"] = os.path.expandvars(os.path.expanduser(raw_dir))
    cfg["port"] = int(cfg.get("port", 8888))
    cfg["host"] = str(cfg.get("host") or "127.0.0.1")
    cfg["openMode"] = str(cfg.get("openMode") or "app")
    cfg["gpuSupported"] = bool(cfg.get("gpuSupported", False))
    return cfg


def state_dir() -> Path:
    base = os.environ.get("XDG_STATE_HOME") or str(Path.home() / ".local" / "state")
    return Path(base) / "inferna-jupyter"


def token_file() -> Path:
    return state_dir() / "token"


def ensure_token() -> str:
    tfile = token_file()
    try:
        if tfile.is_file():
            existing = tfile.read_text(encoding="utf-8").strip()
            if existing:
                return existing
    except Exception:
        pass

    tfile.parent.mkdir(parents=True, exist_ok=True)
    token = secrets.token_hex(24)
    fd = os.open(str(tfile), os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, "w", encoding="utf-8") as fh:
        fh.write(token + "\n")
    return token


def read_token_if_present() -> str:
    try:
        return token_file().read_text(encoding="utf-8").strip()
    except Exception:
        return ""


def systemctl_show(unit: str) -> dict[str, str]:
    props = ["ActiveState", "SubState", "MainPID", "MemoryCurrent"]
    try:
        proc = subprocess.run(
            ["systemctl", "--user", "show", f"--property={','.join(props)}", unit],
            capture_output=True,
            text=True,
            timeout=3,
            check=False,
        )
        result: dict[str, str] = {}
        for line in proc.stdout.splitlines():
            if "=" in line:
                k, v = line.split("=", 1)
                result[k.strip()] = v.strip()
        return result
    except Exception:
        return {}


def read_process_rss_mb(pid: int) -> int | None:
    if pid <= 0:
        return None
    try:
        status_path = Path(f"/proc/{pid}/status")
        for line in status_path.read_text(encoding="utf-8").splitlines():
            if line.startswith("VmRSS:"):
                parts = line.split()
                if len(parts) >= 2:
                    kb = int(parts[1])
                    return max(1, round(kb / 1024))
    except Exception:
        pass
    return None


def resolve_memory_mb(info: dict[str, str]) -> int | None:
    mem_raw = info.get("MemoryCurrent", "")
    if mem_raw.isdigit():
        val = int(mem_raw)
        if 0 < val < (1 << 60):
            return max(1, round(val / (1024 * 1024)))
    pid_raw = info.get("MainPID", "0")
    if pid_raw.isdigit():
        return read_process_rss_mb(int(pid_raw))
    return None


def jupyter_api_get(host: str, port: int, endpoint: str, token: str, timeout: float = 0.8) -> tuple[bool, Any]:
    url = f"http://{host}:{port}{endpoint}"
    headers = {"Accept": "application/json"}
    if token:
        headers["Authorization"] = f"token {token}"
    req = urllib.request.Request(url, headers=headers)
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            raw = resp.read().decode("utf-8", errors="replace")
            return True, json.loads(raw) if raw.strip() else {}
    except Exception:
        return False, None


def get_status(cfg: dict[str, Any]) -> dict[str, Any]:
    cpu_unit = cfg["service"]
    gpu_unit = cfg["gpuService"]

    cpu_info = systemctl_show(cpu_unit)
    gpu_info = systemctl_show(gpu_unit) if cfg["gpuSupported"] else {}

    active_unit = None
    active_mode = None
    active_info: dict[str, str] = {}
    systemd_state = "inactive"

    for mode, unit, info in (
        ("gpu", gpu_unit, gpu_info),
        ("cpu", cpu_unit, cpu_info),
    ):
        st = info.get("ActiveState", "inactive")
        if st in ("active", "activating", "reloading"):
            active_unit = unit
            active_mode = mode
            active_info = info
            systemd_state = st
            break

    host = cfg["host"]
    port = cfg["port"]
    base_url = f"http://{host}:{port}/lab"
    token = read_token_if_present()

    state = "stopped"
    kernels_count = 0
    sessions_out: list[dict[str, str]] = []
    pid = 0
    memory_mb = None

    if active_unit is not None:
        pid_str = active_info.get("MainPID", "0")
        pid = int(pid_str) if pid_str.isdigit() else 0
        memory_mb = resolve_memory_mb(active_info)

        if systemd_state == "activating":
            state = "starting"
        else:
            ok_api, _ = jupyter_api_get(host, port, "/api", token)
            if ok_api:
                state = "running"
                ok_k, kernels_data = jupyter_api_get(host, port, "/api/kernels", token)
                if ok_k and isinstance(kernels_data, list):
                    kernels_count = len(kernels_data)

                ok_s, sessions_data = jupyter_api_get(host, port, "/api/sessions", token)
                if ok_s and isinstance(sessions_data, list):
                    for item in sessions_data:
                        if not isinstance(item, dict):
                            continue
                        name = str(item.get("name") or item.get("path") or "notebook")
                        kernel = item.get("kernel") or {}
                        kname = str(kernel.get("name") or "python")
                        sessions_out.append({"name": name, "kernel": kname})
            else:
                state = "starting"

    return {
        "state": state,
        "mode": active_mode,
        "unit": active_unit or cpu_unit,
        "port": port,
        "host": host,
        "url": base_url,
        "notebookDir": cfg["notebookDir"],
        "openMode": cfg["openMode"],
        "gpuSupported": cfg["gpuSupported"],
        "kernels": kernels_count,
        "sessions": sessions_out,
        "memoryMb": memory_mb,
        "pid": pid,
    }


def run_systemctl(action: str, unit: str) -> int:
    proc = subprocess.run(
        ["systemctl", "--user", action, unit],
        check=False,
    )
    return proc.returncode


def wait_for_ready(cfg: dict[str, Any], token: str, timeout_sec: float = 25.0) -> bool:
    deadline = time.monotonic() + timeout_sec
    while time.monotonic() < deadline:
        ok, _ = jupyter_api_get(cfg["host"], cfg["port"], "/api", token, timeout=0.6)
        if ok:
            return True
        time.sleep(0.25)
    return False


def launch_detached(cmd: list[str]) -> None:
    subprocess.Popen(
        cmd,
        stdin=subprocess.DEVNULL,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        start_new_session=True,
    )


def open_url(url: str, mode: str) -> None:
    if mode == "app":
        for browser in ("google-chrome-stable", "google-chrome", "chromium"):
            exe = shutil.which(browser)
            if exe:
                launch_detached([exe, f"--app={url}"])
                return
    xdg = shutil.which("xdg-open") or "xdg-open"
    launch_detached([xdg, url])


def cmd_status(cfg: dict[str, Any], as_json: bool) -> int:
    snap = get_status(cfg)
    if as_json:
        print(json.dumps(snap, ensure_ascii=False))
        return 0

    state = snap["state"]
    mode = (snap["mode"] or "cpu").upper()
    if state == "running":
        mem = f" · {snap['memoryMb']} MB" if snap["memoryMb"] else ""
        print(f"JupyterLab: RUNNING ({mode}) on {snap['url']} · {snap['kernels']} kernel(s){mem}")
        for sess in snap["sessions"]:
            print(f"  - {sess['name']} [{sess['kernel']}]")
    elif state == "starting":
        print(f"JupyterLab: STARTING ({mode}) on {snap['url']}...")
    else:
        print(f"JupyterLab: STOPPED (notebook dir: {snap['notebookDir']})")
    return 0


def cmd_start(cfg: dict[str, Any], gpu: bool) -> int:
    if gpu and not cfg["gpuSupported"]:
        print("inferna-jupyter-ctl: NVIDIA GPU mode is not enabled on this host.", file=sys.stderr)
        return 1
    ensure_token()
    unit = cfg["gpuService"] if gpu else cfg["service"]
    return run_systemctl("start", unit)


def cmd_stop(cfg: dict[str, Any]) -> int:
    units = [cfg["service"]]
    if cfg["gpuSupported"]:
        units.append(cfg["gpuService"])
    rc = 0
    for unit in units:
        info = systemctl_show(unit)
        if info.get("ActiveState") in ("active", "activating", "reloading", "failed"):
            rc = run_systemctl("stop", unit) or rc
    return rc


def cmd_restart(cfg: dict[str, Any], gpu: bool | None) -> int:
    snap = get_status(cfg)
    if gpu is None:
        use_gpu = snap["mode"] == "gpu"
    else:
        use_gpu = gpu
    if use_gpu and not cfg["gpuSupported"]:
        print("inferna-jupyter-ctl: NVIDIA GPU mode is not enabled on this host.", file=sys.stderr)
        return 1
    ensure_token()
    unit = cfg["gpuService"] if use_gpu else cfg["service"]
    return run_systemctl("restart", unit)


def cmd_open(cfg: dict[str, Any], gpu: bool, open_mode_override: str | None) -> int:
    if gpu and not cfg["gpuSupported"]:
        print("inferna-jupyter-ctl: NVIDIA GPU mode is not enabled on this host.", file=sys.stderr)
        return 1

    token = ensure_token()
    snap = get_status(cfg)

    if gpu and snap["mode"] != "gpu":
        rc = run_systemctl("start", cfg["gpuService"])
        if rc != 0:
            return rc
    elif snap["state"] == "stopped":
        rc = run_systemctl("start", cfg["service"])
        if rc != 0:
            return rc

    if not wait_for_ready(cfg, token):
        print(
            f"inferna-jupyter-ctl: timed out waiting for JupyterLab on {cfg['host']}:{cfg['port']}.",
            file=sys.stderr,
        )
        return 1

    query = urllib.parse.urlencode({"token": token})
    url = f"http://{cfg['host']}:{cfg['port']}/lab?{query}"
    mode = open_mode_override or cfg["openMode"]
    open_url(url, mode)
    return 0


def cmd_open_dir(cfg: dict[str, Any]) -> int:
    nb_dir = Path(cfg["notebookDir"])
    nb_dir.mkdir(parents=True, exist_ok=True)
    xdg = shutil.which("xdg-open") or "xdg-open"
    launch_detached([xdg, str(nb_dir)])
    return 0


def cmd_register_kernel(name: str | None, venv_arg: str | None, display_name: str | None) -> int:
    cwd = Path.cwd()
    venv_dir = Path(venv_arg).expanduser().resolve() if venv_arg else (cwd / ".venv")
    py_exe = venv_dir / "bin" / "python"
    if not py_exe.exists():
        print(f"inferna-jupyter-ctl: Python venv not found at {py_exe}", file=sys.stderr)
        print("Tip: run inside a `python-init` project or pass --venv /path/to/.venv", file=sys.stderr)
        return 1

    raw_name = name or cwd.name
    slug = re.sub(r"[^a-zA-Z0-9._-]+", "-", raw_name).strip("-").lower() or "project-venv"
    label = display_name or f"Python ({raw_name})"

    check = subprocess.run(
        [str(py_exe), "-c", "import ipykernel"],
        capture_output=True,
        check=False,
    )
    if check.returncode != 0:
        print(f"Installing ipykernel into {venv_dir}...")
        uv = shutil.which("uv")
        if uv:
            inst = subprocess.run(
                [uv, "pip", "install", "--python", str(py_exe), "ipykernel"],
                check=False,
            )
        else:
            inst = subprocess.run(
                [str(py_exe), "-m", "pip", "install", "ipykernel"],
                check=False,
            )
        if inst.returncode != 0:
            print("inferna-jupyter-ctl: failed to install ipykernel into the venv.", file=sys.stderr)
            return inst.returncode

    proc = subprocess.run(
        [
            str(py_exe),
            "-m",
            "ipykernel",
            "install",
            "--user",
            "--name",
            slug,
            "--display-name",
            label,
        ],
        check=False,
    )
    if proc.returncode == 0:
        print(f"Registered kernel '{label}' (id: {slug}) from {venv_dir}")
    return proc.returncode


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        prog="inferna-jupyter-ctl",
        description="Control the on-demand Inferna JupyterLab user service.",
    )
    sub = parser.add_subparsers(dest="command", required=True)

    p_status = sub.add_parser("status", help="Show server & kernel status")
    p_status.add_argument("--json", action="store_true", help="Output JSON")

    p_start = sub.add_parser("start", help="Start JupyterLab service")
    p_start.add_argument("--gpu", action="store_true", help="Start with NVIDIA GPU offload")

    sub.add_parser("stop", help="Stop JupyterLab service")

    p_restart = sub.add_parser("restart", help="Restart JupyterLab service")
    p_restart_grp = p_restart.add_mutually_exclusive_group()
    p_restart_grp.add_argument("--gpu", action="store_true", help="Restart in NVIDIA GPU mode")
    p_restart_grp.add_argument("--cpu", action="store_true", help="Restart in CPU mode")

    p_open = sub.add_parser("open", help="Start (if needed) and open JupyterLab")
    p_open.add_argument("--gpu", action="store_true", help="Start/switch to NVIDIA GPU mode before opening")
    p_open_mode = p_open.add_mutually_exclusive_group()
    p_open_mode.add_argument("--app", action="store_true", help="Open in standalone Chrome app window")
    p_open_mode.add_argument("--tab", action="store_true", help="Open in default browser tab")

    sub.add_parser("open-dir", help="Open the Notebooks directory in the file manager")

    p_reg = sub.add_parser("register-kernel", help="Register a project .venv as a Jupyter kernel")
    p_reg.add_argument("name", nargs="?", help="Kernel name (defaults to current directory name)")
    p_reg.add_argument("--venv", help="Path to virtualenv directory (defaults to ./.venv)")
    p_reg.add_argument("--display-name", help="Display label shown inside JupyterLab")

    return parser


def main() -> int:
    parser = build_parser()
    args = parser.parse_args()
    cfg = load_config()

    if args.command == "status":
        return cmd_status(cfg, args.json)
    if args.command == "start":
        return cmd_start(cfg, args.gpu)
    if args.command == "stop":
        return cmd_stop(cfg)
    if args.command == "restart":
        gpu_flag = True if args.gpu else (False if args.cpu else None)
        return cmd_restart(cfg, gpu_flag)
    if args.command == "open":
        mode_override = "app" if args.app else ("tab" if args.tab else None)
        return cmd_open(cfg, args.gpu, mode_override)
    if args.command == "open-dir":
        return cmd_open_dir(cfg)
    if args.command == "register-kernel":
        return cmd_register_kernel(args.name, args.venv, args.display_name)
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
