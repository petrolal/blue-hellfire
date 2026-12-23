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

This is plain dotfiles: configuration files for tools you already have
installed, symlinked into place by one script. It does not install
packages, build anything, touch system files, or require `sudo`. Install
GNOME, GNOME Terminal, Fish, fastfetch, btop, etc. yourself however you like
(`dnf`, Flatpak, whatever) — this repo only configures them once they're
there.

## What's Here

- **Terminal & Shell ([`gnome-terminal/`](gnome-terminal/), [`fish/`](fish/), [`starship/`](starship/)):**
  - A GNOME Terminal profile (colors/font, loaded onto your existing default profile via `dconf`), Fish shell config (with a preserved `~/.config/fish/user-fish.fish` for your own local overrides), and a Starship prompt.
- **TUI Kit ([`btop/`](btop/), [`yazi/`](yazi/), [`cava/`](cava/), [`bat/`](bat/)):**
  - `btop` resource monitor, `yazi` file manager (`y` wrapper with Kitty image previews), `cava` audio visualizer, `bat` syntax-highlighted paging — all themed to match.
- **System Info ([`fastfetch/`](fastfetch/), [`branding/`](branding/)):**
  - A themed `fastfetch` config (`dash` alias) with an ASCII logo, plus a `compact.jsonc` variant shown on new shell startup.
- **GNOME Theme ([`gnome/`](gnome/)):**
  - Custom `Inferna` GNOME Shell/GTK4/GTK3 theme and wallpaper, applied/reloaded via `inferna-theme`.
  - `inferna-extensions save|load` snapshots the dconf settings of whatever GNOME Shell extensions you've already installed — it doesn't install any.
- **Gaming/Graphics Overlays ([`mangohud/`](mangohud/), [`qt6ct/`](qt6ct/)):**
  - MangoHud and Qt6 theme config to match the rest.
- **Editor Themes ([`vscode/`](vscode/), [`nvim/`](nvim/), [`zed/`](zed/)):**
  - Not symlinked by `install.sh` (merging them could clobber your own editor config) — copy them in yourself:
    - **VS Code**: merge [`vscode/fedora-hellfire.settings.json`](vscode/fedora-hellfire.settings.json)'s two keys into `~/.config/Code/User/settings.json`.
    - **Neovim**: copy/symlink [`nvim/colors/fedora-hellfire.lua`](nvim/colors/fedora-hellfire.lua) into your own `colors/` directory, then `:colorscheme fedora-hellfire`.
    - **Zed**: copy [`zed/themes/fedora-hellfire.json`](zed/themes/fedora-hellfire.json) into `~/.config/zed/themes/`, then set `"theme": "Fedora Hellfire"` in Zed's `settings.json`.

## Install

```bash
git clone https://github.com/petrolal/inferna-dotfiles.git ~/inferna-dotfiles
cd ~/inferna-dotfiles
./install.sh          # asks once before changing anything
./install.sh --yes    # or skip the prompt
```

What it does:
- Symlinks every config file into `~/.config/...` (and theme files into `~/.themes/`).
- Backs up anything it replaces to `~/.config/inferna-dotfiles-backup/<time>/` first.
- Creates `~/.config/fish/user-fish.fish` from a template if it doesn't already exist (never overwritten afterward).
- Applies the `Inferna` GNOME theme once, at the end (only if a GNOME/D-Bus session is detected — safe to run from a plain terminal too, it just skips that step).
- Loads the Inferna color profile onto GNOME Terminal's existing default profile, if `gnome-terminal` is installed.

Nothing here needs root, installs a package, or touches a file outside `$HOME`.

## Useful Commands

| Command | Description |
| --- | --- |
| `inferna-theme Inferna` | Apply / live-reload the Inferna GNOME, GTK & cursor theme |
| `inferna-theme --list` / `--reset` | List available themes / revert to GNOME defaults |
| `inferna-extensions save` / `load` | Snapshot or restore GNOME extension dconf settings |
| `dash` | Full themed `fastfetch` dashboard |
| `btop` / `y` / `cava` | Resource monitor, Yazi file manager, audio visualizer |

## Docs

- [Como funciona o rice no GNOME](docs/gnome-rice-guide.md)

## License

GNU General Public License v3.0 (GPL-3.0-or-later). See [LICENSE](LICENSE).
