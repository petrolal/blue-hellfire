# Package maintenance

## Single source of truth

`inferna-dotfiles/nixos/` is the one and only flake, and `nixos/flake.lock` is the one and only lock file — for every machine. Nothing else holds independent information:

- `/etc/nixos` is just a **symlink** to `~/inferna-dotfiles/nixos`. There is no separate wrapper flake, no second `flake.lock` anywhere else, and `nixos-rebuild`/`inferna-rebuild` always evaluate the repo's own `nixos#<hostname>` directly.
- Each real machine is one file, `nixos/hosts/<hostname>.nix` (plus `nixos/hosts/<hostname>-hardware-configuration.nix`), committed to git. `nixos/flake.nix` auto-discovers every file in `nixos/hosts/` and turns it into a `nixosConfigurations` entry.
- `scripts/bootstrap.sh` writes/updates these two files directly in the repo (and commits them) instead of generating anything outside it. It then makes sure `/etc/nixos` is a symlink into `nixos/`, backing up whatever used to be there first.

## Lifecycle

| Stage | Command | Notes |
|---|---|---|
| Fresh install / re-provision this machine | `bootstrap.sh` | Writes `nixos/hosts/<hostname>.nix`, symlinks `/etc/nixos`, then `nixos-rebuild switch`es against the repo. Uses whatever `nixos/flake.lock` already has committed. |
| Fresh install with the newest pins | `bootstrap.sh --update-packages` | Same, but runs a full `nix flake update` in `nixos/` and commits the result first. |
| Get newer packages (nixpkgs, tarot-ide, claude-desktop, antigravity-nix, everything) | `inferna-update-packages` | Runs a full `nix flake update` in `nixos/` and commits `flake.lock` if it changed. Review the diff (`git -C ~/inferna-dotfiles log -1 -p`), then `git push` when happy. Pass explicit input names (`inferna-update-packages nixpkgs`) to bump just one instead of everything. |
| Routine switch after a pull | `inferna-rebuild` | Applies whatever `nixos/flake.lock` already says. **Does not** fetch newer packages by itself. |
| Both in one step | `inferna-rebuild --update-packages` | Runs `inferna-update-packages` first, then the normal rebuild. |
| Automatic, in the background | *(nothing — it just happens)* | A `systemd --user` timer (`nixos/modules/package-updates.nix`, `dotfiles.packageUpdates.*`) runs `inferna-update-packages` weekly whenever you're logged in. It only checks + commits — it never runs `inferna-rebuild` for you. If it commits something, you get a desktop notification and a one-line heads-up next time you open a terminal (`~/.local/state/inferna/update-available`), until you run `inferna-rebuild` (which clears it). |

## Adding a new machine

1. Run `bootstrap.sh` on it. It detects hardware/GPU/bootloader, writes `nixos/hosts/<hostname>.nix` and `nixos/hosts/<hostname>-hardware-configuration.nix`, commits them, symlinks `/etc/nixos`, and switches.
2. `git push` from that machine (or any machine) so the rest of your fleet sees the new host.

## Adding a new personal package

1. Add it as a flake input in `nixos/flake.nix`.
2. Wire it in through the `infernaModule` overlay, the same way `tarot-ide` is (`nixos/flake.nix`, the `nixpkgs.overlays` block).

`inferna-update-packages` (no arguments) already bumps every input, including this new one — there's no separate list to maintain.
