{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.dotfiles.packageUpdates;

  # Check-and-commit only -- never rebuilds/switches the live system (see
  # docs/package-maintenance.md). Leaves a state marker + desktop
  # notification when nixos/flake.lock actually got a new commit, so you
  # notice and run `inferna-rebuild` yourself when it's convenient.
  updateCheckScript = pkgs.writeShellApplication {
    name = "inferna-update-packages-timer";
    runtimeInputs = with pkgs; [ git libnotify ];
    text = ''
      repo="${config.dotfiles.repoPath}"
      state_dir="''${XDG_STATE_HOME:-$HOME/.local/state}/inferna"
      mkdir -p "$state_dir"

      before="$(git -C "$repo" rev-parse HEAD)"
      inferna-update-packages
      after="$(git -C "$repo" rev-parse HEAD)"

      if [[ "$before" != "$after" ]]; then
        date -Is > "$state_dir/update-available"
        notify-send -a "Inferna" "Package update ready" "New flake.lock committed -- run inferna-rebuild to apply." 2>/dev/null || true
      fi
    '';
  };
in
{
  options.dotfiles.packageUpdates = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Periodically run inferna-update-packages on a timer (check + commit only -- never auto-rebuilds the live system).";
    };

    onCalendar = lib.mkOption {
      type = lib.types.str;
      default = "weekly";
      description = "systemd OnCalendar schedule for the package-update check.";
    };
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ updateCheckScript ];

    systemd.user.services.inferna-update-packages-timer = {
      description = "Inferna: check for and commit newer package pins";
      # inferna-update-packages itself lives in environment.systemPackages
      # (nixos/modules/hardware.nix); make sure it (and git/nix) resolve
      # regardless of what PATH the user systemd instance starts with.
      path = [ "/run/current-system/sw" ];
      serviceConfig = {
        Type = "oneshot";
        ExecStart = "${updateCheckScript}/bin/inferna-update-packages-timer";
      };
    };

    systemd.user.timers.inferna-update-packages-timer = {
      description = "Inferna package-update check timer";
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnCalendar = cfg.onCalendar;
        Persistent = true;
        RandomizedDelaySec = "30m";
      };
    };
  };
}
