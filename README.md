<div align="center">

<h1>blue-hellfire</h1>

<p><strong>Inferna GNOME Rice — "Fedora Blue Hellfire" Theme for Fedora Workstation.</strong><br>
A cohesive obsidian/volcanic-stone, Fedora-blue, and cyan-glow terminal & desktop theme — Ghostty, Fish, Starship, a TUI kit, Qt6, MangoHud, a matching GNOME Shell/GTK theme, and editor themes for VS Code, Neovim & Zed.</p>

<p>
<img alt="Fedora" src="https://img.shields.io/badge/Fedora-Workstation-294172?style=flat-square&logo=fedora&logoColor=white">
<img alt="GNOME" src="https://img.shields.io/badge/GNOME-Wayland-3c6eb4?style=flat-square&logo=gnome&logoColor=white">
<a href="LICENSE"><img alt="GPL-3.0" src="https://img.shields.io/badge/license-GPL--3.0-db3279?style=flat-square"></a>
</p>

</div>

This is plain dotfiles: configuration files symlinked into place by one
script. The dotfiles step itself does not install packages, touch system
files, or require `sudo`. Installing the tools is opt-in: `install.sh`
first offers [`scripts/10-essentials.sh`](scripts/10-essentials.sh) to
install them with `dnf`, or you can say no and install Ghostty,
Fish, fastfetch, btop, etc. yourself however you like.

The one exception is opt-in: before the dotfiles, `install.sh` runs each
script in [`scripts/`](scripts/), and each one asks before doing anything.
These *do* install software — see Optional Installers below.

## What's Here

- **Terminal & Shell ([`ghostty/`](ghostty/), [`fish/`](fish/), [`starship/`](starship/)):**
  - Ghostty with the Inferna palette and FiraCode Nerd Font, set as the default terminal (Ctrl+Alt+T, "Open in Terminal"), plus Fish shell config and a Starship prompt. Ghostty replaces Fedora's Ptyxis because it supports Kitty graphics animation, which the startup logo needs (`sudo dnf remove ptyxis` if you want only one Terminal app).
  - **Fish defaults vs. personal config:** [`fish/config.fish`](fish/config.fish) holds the defaults every install gets. It loads your personal files *first*, so anything you set there wins and the defaults only fill the gaps:
    - `fish/users/<username>.fish`: per-user, tracked in git so it follows you to every machine.
    - `~/.config/fish/user-fish.fish`: this machine only, never tracked.

    Both are created from [`fish/user-fish.fish.example`](fish/user-fish.fish.example) if missing and are never overwritten. Your own aliases, functions and colors replace the Inferna ones of the same name. To switch a default off entirely, set `inferna_colors`, `inferna_aliases`, `inferna_prompt` or `inferna_startup_fetch` to `0`.
- **TUI Kit ([`btop/`](btop/), [`yazi/`](yazi/), [`cava/`](cava/), [`bat/`](bat/)):**
  - `btop` resource monitor, `yazi` file manager (`y` wrapper with Kitty image previews), `cava` audio visualizer, `bat` syntax-highlighted paging — all themed to match.
- **System Info ([`fastfetch/`](fastfetch/), [`branding/`](branding/)):**
  - A themed `fastfetch` config (`dash` alias) with an ASCII logo, plus a `compact.jsonc` variant shown on new shell startup.
- **Pixel-Art Logo ([`logo/`](logo/)):**
  - A 4-frame sprite (the rune-carved infinity "f" in blue hellfire, [`logo/sprite-sheet.jpeg`](logo/sprite-sheet.jpeg)), cut into aligned frames in [`logo/frames/`](logo/frames/). [`hellfire-fetch`](logo/hellfire-fetch) prints compact `fastfetch` with the sprite beside it, scaled to exactly fastfetch's height, on every new shell.
  - **Ghostty (and Kitty, WezTerm):** the frames are uploaded once through the Kitty graphics protocol and the *terminal* loops them forever (the same method the old 3D ring used), so the animation never stops and the prompt is usable immediately.
  - **Other terminals** (e.g. Ptyxis: VTE has no image support): the sprite is drawn as true-color half-block text and animated by a short-lived process: 3 seconds by default (`set -g inferna_logo_seconds N` in your personal file, `0` for still), and any key stops it early and still reaches the prompt. `hellfire` replays it until a key is pressed.
  - To use another sprite sheet: `logo/make-frames.py SHEET --frames N` (needs `python3-pillow`).
- **GNOME Theme ([`gnome/`](gnome/)):**
  - Custom `Inferna` GNOME Shell/GTK4/GTK3 theme and wallpaper, applied/reloaded via `inferna-theme`.
  - `inferna-extensions save|load` snapshots the dconf settings of whatever GNOME Shell extensions you've already installed — it doesn't install any.
- **Gaming/Graphics Overlays ([`mangohud/`](mangohud/), [`qt6ct/`](qt6ct/)):**
  - MangoHud and Qt6 theme config to match the rest.
- **Editor Themes ([`vscode/`](vscode/), [`nvim/`](nvim/), [`zed/`](zed/)):**
  - **VS Code** and **Zed**: `install.sh` symlinks [`vscode/settings.json`](vscode/settings.json) and [`zed/settings.json`](zed/settings.json) (and the Zed theme file) straight to `~/.config/Code/User/settings.json` and `~/.config/zed/`. Unlike every other file in this repo, these are your *whole* settings.json, not just the rice colors — this repo is the source of truth for all of your VS Code/Zed settings, personal ones included, not just the theme.
  - **Neovim**: not symlinked (there's no single settings file to take over) — copy/symlink [`nvim/colors/blue-hellfire.lua`](nvim/colors/blue-hellfire.lua) into your own `colors/` directory yourself, then `:colorscheme blue-hellfire`.

## Install

On a fresh Fedora Workstation:

1. Log in to your **GNOME session** and open a terminal there. The theme, terminal shortcut and extensions are written to GNOME's settings, which needs the running session. From a TTY or SSH those steps are skipped.
2. Clone and run:
   ```bash
   git clone https://github.com/petrolal/blue-hellfire.git ~/blue-hellfire
   cd ~/blue-hellfire
   ./install.sh          # check/uncheck optional installers, then confirm once
   ./install.sh --yes    # or install everything without asking (sudo/chsh still ask for your password)
   ```
   Leave every box checked (the default) for the full look (packages, fonts, cursor, extensions).
3. **Log out and back in** once. That loads the new extensions and the Shell theme, Fish as your login shell, and `QT_QPA_PLATFORMTHEME=qt6ct` for Qt apps.
4. Optional: commit `fish/users/$USER.fish` so your personal Fish config follows you.

Re-running `./install.sh` is safe: it only installs what's missing and backs up anything it replaces.

What it does:
- Symlinks every config file into `~/.config/...` (and theme files into `~/.themes/`), so editing the live config edits the repo. The only things that aren't links: your personal `~/.config/fish/user-fish.fish` (yours, untracked), and GNOME settings, which live in dconf (extension settings load from `gnome/extensions.dconf`).
- Backs up anything it replaces to `~/.config/blue-hellfire-backup/<time>/` first.
- Creates `fish/users/$USER.fish` (commit it) and `~/.config/fish/user-fish.fish` from the template if they don't already exist (never overwritten afterward).
- Applies the `Inferna` GNOME theme once, at the end (only if a GNOME/D-Bus session is detected — safe to run from a plain terminal too, it just skips that step).
- Links the Ghostty config, makes Ghostty the default terminal and binds Ctrl+Alt+T to it.
- Symlinks `vscode/settings.json` and `zed/settings.json` in whole (see the Editor Themes note above — back up your current ones first if you haven't merged your own settings into this repo's copies yet).

Nothing in the dotfiles step needs root, installs a package, or touches a file outside `$HOME`.

## Optional Installers

Before the dotfiles, `install.sh` shows a checkbox menu (all checked by default) for which of `scripts/*.sh` to run — toggle numbers, `a`/`n` for all/none, Enter to confirm — then runs the ones you kept checked, no further per-installer prompt (`./install.sh --yes` skips the menu and keeps everything checked). Each script can also be run directly, in which case it asks `[y/N]` on its own (or skips the prompt with `--yes`). They use `sudo dnf` only for packages that are missing.

- **[`scripts/10-essentials.sh`](scripts/10-essentials.sh)** — the tools these dotfiles configure: fish, Ghostty, fastfetch, python3 (runs the logo animation), btop, cava, bat, eza, zoxide, fzf, mangohud, qt6ct, the `adw-gtk3` theme, the GNOME user-theme extension, plus Ghostty, starship and yazi from COPR (`scottames/ghostty`, `atim/starship`, `lihaohong/yazi`). Also downloads FiraCode Nerd Font (the default font for Ghostty, GNOME's monospace setting, qt6ct, VS Code and Zed) and the Bibata-Modern-Ice cursor into `~/.local/share/`, and offers to make Fish your login shell.
- **[`scripts/20-dev-tools.sh`](scripts/20-dev-tools.sh)** — pyenv + latest Python 3, SDKMAN (just the `sdk` tool), and nvm + latest Node & npm, all under `$HOME`; plus Terraform (HashiCorp's repo), Ansible (Fedora) and **rootless Docker** (Docker CE repo). The Docker daemon runs as your user through `systemctl --user`, with no root daemon and no `docker` group. The `rootless` CLI context is selected, and `DOCKER_HOST` is set from your next login for tools that ignore contexts (Testcontainers, IDEs). The Python tools are wired into Fish via [`fish/conf.d/inferna-dev-tools.fish`](fish/conf.d/inferna-dev-tools.fish). Uses sudo only to add the two vendor repos and install missing packages. Leaves `~/.bashrc`/`~/.zshrc` alone.
  - `sdk` and `nvm` work in Fish through small bash wrappers. New Fish shells follow `nvm alias default` automatically; `nvm use` only affects the bash subshell, so it can't switch the current Fish session.
- **[`scripts/30-gnome-extensions.sh`](scripts/30-gnome-extensions.sh)** — installs and enables the extensions whose settings are in `gnome/extensions.dconf`: Blur my Shell and Caffeine (dnf), and Rounded Window Corners Reborn, Space Bar and GameMode (from extensions.gnome.org — Fedora's GameMode package lags behind new GNOME releases, into `~/.local/share/gnome-shell/extensions/`).
- **[`scripts/40-gaming.sh`](scripts/40-gaming.sh)** — the gaming stack, built around **Steam** and what it needs to run games: `steam` from RPM Fusion nonfree (it pulls the 32-bit Mesa/SDL/glibc runtime libraries), `steam-devices` (controller udev rules), `gamescope`, `gamemode` and `mangohud`. With the RPM Fusion NVIDIA driver installed it also adds `xorg-x11-drv-nvidia-libs.i686`, the 32-bit NVIDIA libraries Steam and 32-bit/Proton games need on the NVIDIA GPU. It enables Fedora's bundled `rpmfusion-nonfree-steam` repo, or adds RPM Fusion free + nonfree when that repo is absent. Suggested Steam launch options: `gamemoderun mangohud %command%`.
- **[`scripts/50-ides.sh`](scripts/50-ides.sh)** — the **IDEs** category: the **Eclipse Installer** (Oomph), JRE bundled, and by default **Spring Tool Suite** (STS, "Spring Tools for Eclipse") too — both into `~/.local/share/` side by side (`eclipse-installer/`, `spring-tool-suite/`), each symlinked under `~/.local/bin/` and given a GNOME app entry (`Categories=Development;IDE;` — `IDE` is a registered freedesktop.org *additional* category under the required `Development` one, so both group correctly in GNOME). Neither has a stable "latest" URL: Eclipse's newest quarterly release train (`download.eclipse.org/oomph/epp/<train>/R/`, trains ship March/June/September/December) is resolved by stepping back a quarter at a time until one is published; STS's newest build is scraped off its own download page (`spring.io/tools`). No sudo; nothing outside `$HOME`. To add another IDE to this category later, follow the same shape (resolve → install under `$apps_dir` → symlink → desktop entry).

## Repo Layout for `install.sh`

`install.sh` only prompts and orchestrates. Each dotfiles step is its own file in [`install/`](install/) (`fastfetch`, `gnome`, `shell`, `tui`, `editors`, `terminal`), sourced in that order and sharing the `save`/`place` backup-and-symlink helpers from `install/lib.sh`. To add a step, create `install/<name>.sh` and add its name to the list in `install.sh`.

## Useful Commands

| Command | Description |
| --- | --- |
| `inferna-theme Inferna` | Apply / live-reload the Inferna GNOME, GTK & cursor theme |
| `inferna-theme --list` / `--reset` | List available themes / revert to GNOME defaults |
| `inferna-extensions save` / `load` | Snapshot or restore GNOME extension dconf settings |
| `inferna-extensions enable <uuid>...` | Enable extensions (even ones GNOME hasn't loaded yet) |
| `dash` | Full themed `fastfetch` dashboard |
| `hellfire` | Compact `fastfetch` with the pixel-art logo (loops forever in Ghostty; until a key in text-only terminals) |
| `btop` / `y` / `cava` | Resource monitor, Yazi file manager, audio visualizer |

## Docs

- [Como funciona o rice no GNOME](docs/gnome-rice-guide.md)

## License

GNU General Public License v3.0 (GPL-3.0-or-later). See [LICENSE](LICENSE).
