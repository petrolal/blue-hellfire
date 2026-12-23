<div align="center">

<h1>inferna-dotfiles</h1>

<p><strong>Inferna GNOME Rice — "Fedora Blue Hellfire" Theme for Fedora Workstation.</strong><br>
A cohesive obsidian/volcanic-stone, Fedora-blue, and cyan-glow terminal & desktop theme — GNOME Terminal, Fish, Starship, a TUI kit, Qt6, MangoHud, a matching GNOME Shell/GTK theme, and editor themes for VS Code, Neovim & Zed.</p>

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
install them with `dnf`, or you can say no and install GNOME Terminal,
Fish, fastfetch, btop, etc. yourself however you like.

One exception: `install.sh` also compiles [`inferna-ring`](ring/), a small
C + GLSL program, into `ring/build/` (linked to `~/.local/bin/inferna-ring`) using whatever
`gcc`/EGL/GLESv2 dev headers you already have. It's what draws the live 3D
Fedora ring (`ring3d` alias, or automatically beside fastfetch on shell
startup in a Kitty-graphics-protocol terminal like Ghostty — GNOME Terminal
can't render it, so there it just stays out of the way). If those dev
headers aren't installed, the build is skipped with a one-line notice and
nothing else is affected.

The other exception is opt-in: before the dotfiles, `install.sh` runs each
script in [`scripts/`](scripts/), and each one asks before doing anything.
These *do* install software — see Optional Installers below.

## What's Here

- **Terminal & Shell ([`gnome-terminal/`](gnome-terminal/), [`fish/`](fish/), [`starship/`](starship/)):**
  - A GNOME Terminal profile (colors/font, loaded onto your existing default profile via `dconf`), Fish shell config, and a Starship prompt.
  - **Fish defaults vs. personal config:** [`fish/config.fish`](fish/config.fish) holds the defaults every install gets. It loads your personal files *first*, so anything you set there wins and the defaults only fill the gaps:
    - `fish/users/<username>.fish`: per-user, tracked in git so it follows you to every machine.
    - `~/.config/fish/user-fish.fish`: this machine only, never tracked.

    Both are created from [`fish/user-fish.fish.example`](fish/user-fish.fish.example) if missing and are never overwritten. Your own aliases, functions and colors replace the Inferna ones of the same name. To switch a default off entirely, set `inferna_colors`, `inferna_aliases`, `inferna_prompt` or `inferna_startup_fetch` to `0`.
- **TUI Kit ([`btop/`](btop/), [`yazi/`](yazi/), [`cava/`](cava/), [`bat/`](bat/)):**
  - `btop` resource monitor, `yazi` file manager (`y` wrapper with Kitty image previews), `cava` audio visualizer, `bat` syntax-highlighted paging — all themed to match.
- **System Info ([`fastfetch/`](fastfetch/), [`branding/`](branding/)):**
  - A themed `fastfetch` config (`dash` alias) with an ASCII logo, plus a `compact.jsonc` variant shown on new shell startup.
- **3D Ring ([`ring/`](ring/)):**
  - `inferna-ring`, a C + GLSL (OpenGL ES/EGL) renderer compiled by `install.sh`. Draws a live, animated 3D Fedora ring via the Kitty graphics protocol — manually with `ring3d`, or automatically beside compact `fastfetch` on shell startup in a compatible terminal (Ghostty; GNOME Terminal falls back to plain `fastfetch`).
- **GNOME Theme ([`gnome/`](gnome/)):**
  - Custom `Inferna` GNOME Shell/GTK4/GTK3 theme and wallpaper, applied/reloaded via `inferna-theme`.
  - `inferna-extensions save|load` snapshots the dconf settings of whatever GNOME Shell extensions you've already installed — it doesn't install any.
- **Gaming/Graphics Overlays ([`mangohud/`](mangohud/), [`qt6ct/`](qt6ct/)):**
  - MangoHud and Qt6 theme config to match the rest.
- **Editor Themes ([`vscode/`](vscode/), [`nvim/`](nvim/), [`zed/`](zed/)):**
  - **VS Code** and **Zed**: `install.sh` symlinks [`vscode/settings.json`](vscode/settings.json) and [`zed/settings.json`](zed/settings.json) (and the Zed theme file) straight to `~/.config/Code/User/settings.json` and `~/.config/zed/`. Unlike every other file in this repo, these are your *whole* settings.json, not just the rice colors — this repo is the source of truth for all of your VS Code/Zed settings, personal ones included, not just the theme.
  - **Neovim**: not symlinked (there's no single settings file to take over) — copy/symlink [`nvim/colors/fedora-hellfire.lua`](nvim/colors/fedora-hellfire.lua) into your own `colors/` directory yourself, then `:colorscheme fedora-hellfire`.

## Install

```bash
git clone https://github.com/petrolal/inferna-dotfiles.git ~/inferna-dotfiles
cd ~/inferna-dotfiles
./install.sh          # asks once before changing anything
./install.sh --yes    # or skip the prompt
```

What it does:
- Symlinks every config file into `~/.config/...` (and theme files into `~/.themes/`), so editing the live config edits the repo. The only things that aren't links: your personal `~/.config/fish/user-fish.fish` (yours, untracked), and GNOME/GNOME Terminal settings, which live in dconf and are loaded from `gnome-terminal/profile.dconf` / `gnome/extensions.dconf` instead.
- Compiles [`inferna-ring`](ring/) into `ring/build/` and links it to `~/.local/bin/inferna-ring` (skipped harmlessly if `gcc`/EGL/GLESv2 dev headers are missing).
- Backs up anything it replaces to `~/.config/inferna-dotfiles-backup/<time>/` first.
- Creates `fish/users/$USER.fish` (commit it) and `~/.config/fish/user-fish.fish` from the template if they don't already exist (never overwritten afterward).
- Applies the `Inferna` GNOME theme once, at the end (only if a GNOME/D-Bus session is detected — safe to run from a plain terminal too, it just skips that step).
- Loads the Inferna color profile onto GNOME Terminal's existing default profile, if `gnome-terminal` is installed.
- Symlinks `vscode/settings.json` and `zed/settings.json` in whole (see the Editor Themes note above — back up your current ones first if you haven't merged your own settings into this repo's copies yet).

Nothing in the dotfiles step needs root, installs a package, or touches a file outside `$HOME` — the one build step (`inferna-ring`) only writes inside the repo's `ring/build/`.

## Optional Installers

Before the dotfiles, `install.sh` runs every executable `scripts/*.sh` in name order. Each asks `[y/N]` on its own (or skips the prompt with `./install.sh --yes`), and each can also be run directly. Both use `sudo dnf`, and only for packages that are missing.

- **[`scripts/10-essentials.sh`](scripts/10-essentials.sh)** — the tools these dotfiles configure: fish, fastfetch, btop, cava, bat, gnome-terminal, mangohud, qt6ct, the `inferna-ring` build deps, plus starship and yazi from COPR (`atim/starship`, `lihaohong/yazi`).
- **[`scripts/20-dev-tools.sh`](scripts/20-dev-tools.sh)** — pyenv + latest Python 3, SDKMAN (just the `sdk` tool), and nvm + latest Node & npm, all under `$HOME`, wired into Fish via a generated `~/.config/fish/conf.d/inferna-dev-tools.fish`. Uses sudo only for missing Python build headers. Leaves `~/.bashrc`/`~/.zshrc` alone.
  - `sdk` and `nvm` work in Fish through small bash wrappers. New Fish shells follow `nvm alias default` automatically; `nvm use` only affects the bash subshell, so it can't switch the current Fish session.

## Repo Layout for `install.sh`

`install.sh` only prompts and orchestrates. Each dotfiles step is its own file in [`install/`](install/) (`fastfetch`, `gnome`, `ring`, `shell`, `tui`, `editors`, `terminal`), sourced in that order and sharing the `save`/`place` backup-and-symlink helpers from `install/lib.sh`. To add a step, create `install/<name>.sh` and add its name to the list in `install.sh`.

## Useful Commands

| Command | Description |
| --- | --- |
| `inferna-theme Inferna` | Apply / live-reload the Inferna GNOME, GTK & cursor theme |
| `inferna-theme --list` / `--reset` | List available themes / revert to GNOME defaults |
| `inferna-extensions save` / `load` | Snapshot or restore GNOME extension dconf settings |
| `dash` | Full themed `fastfetch` dashboard |
| `ring3d` | Interactive high-resolution live 3D GLSL Fedora ring (Kitty-protocol terminals) |
| `btop` / `y` / `cava` | Resource monitor, Yazi file manager, audio visualizer |

## Docs

- [Como funciona o rice no GNOME](docs/gnome-rice-guide.md)

## License

GNU General Public License v3.0 (GPL-3.0-or-later). See [LICENSE](LICENSE).
