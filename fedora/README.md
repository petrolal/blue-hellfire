# Fedora provisioning

Fedora counterpart of `../nixos/`: this mirrors `nixos/modules/*.nix` 1:1
(see the table below) but provisions with dnf/COPR/RPM Fusion/Flatpak/
GitHub-release downloads instead of a Nix flake. Purely additive — nothing
under `../nixos/` is read-write here, only read (shared assets: wallpaper,
GDM CSS, the ring renderer source, the two custom GNOME extensions,
`vscode-extensions/`).

The 3D ring (Plymouth boot splash + the `ring3d`/fastfetch-startup terminal
animation) renders a different shape per distro: NixOS keeps its single
hexagram ring (`nixos/pkgs/inferna-ring/ring.frag`), Fedora renders a
forged, barbed version of Fedora's actual "f" mark
(`fedora/assets/ring-fedora.frag`, centerline traced directly off the real
logo: hook, stem, crossbar, tapering tail-curl). Same `main.c` driver, two
shaders.

Run `./bootstrap.sh --help` for options (`--profile full|dev|minimal`,
`--yes`, `--gpu <vendor>`). It runs every `modules/*.sh` script in order,
then `../install.sh` for the shared rice layer (fish, ghostty, starship,
btop, yazi, cava, bat, qt6ct, GNOME themes — identical on both distros).

| `fedora/modules/*.sh` | NixOS equivalent |
|---|---|
| `packages.sh` | `modules/packages.nix` |
| `desktop.sh` | `modules/desktop.nix` |
| `fonts.sh` | `modules/fonts.nix` |
| `gnome.sh` | `modules/gnome.nix` (user-session half) |
| `gdm-theme.sh` | `modules/gnome.nix` (GDM half) |
| `plymouth.sh` | `modules/plymouth.nix` + `pkgs/inferna-ring` + `pkgs/inferna-plymouth` |
| `nvidia.sh` | `modules/nvidia.nix` |
| `gaming.sh` | `modules/gaming.nix` |
| `development.sh` | `modules/development.nix` (mise instead of shell.nix) |
| `sdkman.sh` | `modules/sdkman.nix` |
| `containers.sh` | `modules/containers.nix` |
| `ollama.sh` | `modules/ollama.nix` |
| `jupyter.sh` | `modules/jupyter.nix` + `pkgs/inferna-jupyter` |
| `ai-telemetry.sh` | the ai-telemetry half of `modules/gnome.nix` + `pkgs/inferna-ai-telemetry` |
| `custom-apps.sh` | tarot-ide/claude-desktop/anthropic-cli/bruno from `modules/packages.nix` |
| `vscode-extensions.sh` | `pkgs/inferna-vscode-extensions` |
| `first-login.sh` | `modules/first-login.nix` |
| `package-updates.sh` | `modules/package-updates.nix` (simpler: no flake.lock, just `dnf check-update`) |

Not ported — `modules/nix-ld.nix`: no Fedora equivalent needed, it only
exists to patch a NixOS-specific FHS gap.

## Known fragile parts (re-run after these, they don't survive automatically)

- **`gdm-theme.sh`'s gresource patch** (Level 2) is a direct overwrite of
  `/usr/share/gnome-shell/gnome-shell-theme.gresource`. A `dnf update
  gnome-shell` replaces that file with the stock one — re-run `gdm-theme.sh`
  after updating gnome-shell. Level 1 (the dconf `gdm` profile) is safe and
  survives updates.
- **`plymouth.sh`**'s theme can similarly get its default-theme pointer
  reset by a `dnf update plymouth` — re-run it after updating plymouth.

## Manual checklist after a real Fedora install (can't be verified in a container)

- [ ] Reboot: Plymouth shows the spinning 3D ring during boot.
- [ ] GDM login screen shows the blurred Inferna wallpaper + themed CSS.
- [ ] Log in: GNOME top bar shows the AI-telemetry widget and (if enabled)
      the Jupyter widget.
- [ ] `ring3d` in Ghostty shows the live 3D ring (fish alias, already in
      `fish/config.fish`).
- [ ] `inferna-jupyter-ctl open` starts JupyterLab in its own window.

## tarot-ide extensions directory

`vscode-extensions.sh` defaults `TAROT_EXTENSIONS_DIR` to `~/.vscode/extensions`.
Verify the real directory tarot-ide actually reads on first launch (it may
rebrand this, like VSCodium's `~/.vscode-oss/extensions`) and override via
`TAROT_EXTENSIONS_DIR=... ./bootstrap.sh` if it differs.
