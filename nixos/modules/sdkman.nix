{
  config,
  lib,
  pkgs,
  ...
}:

# SDKMAN! bootstrap. Unlike the per-project jvm-init/dev-init templates in
# development.nix, SDKMAN manages its own mutable ~/.sdkman (self-update via
# `sdk upgrade`, candidates via `sdk install`), so it can't be a plain,
# read-only Nix store package. Instead a user-level systemd service runs the
# official installer once, idempotently, leaving SDKMAN to manage itself
# from then on. Fish gets the `sdk` command via the sdkman-for-fish plugin,
# which reads the same ~/.sdkman state without needing to `source` SDKMAN's
# bash-only init script.
let
  cfg = config.dotfiles.sdkman;

  sdkmanInit = pkgs.writeShellApplication {
    name = "inferna-sdkman-init";
    runtimeInputs = with pkgs; [
      bash
      curl
      zip
      unzip
      gnutar
      gnused
      findutils
    ];
    text = ''
      set -euo pipefail

      sdkman_dir="''${SDKMAN_DIR:-$HOME/.sdkman}"
      if [[ -f "$sdkman_dir/bin/sdkman-init.sh" ]]; then
        exit 0
      fi

      export SDKMAN_DIR="$sdkman_dir"
      curl -s "https://get.sdkman.io" | bash
    '';
  };
in
{
  options.dotfiles.sdkman.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "Bootstrap SDKMAN! into ~/.sdkman on login and expose `sdk` in fish.";
  };

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [
      pkgs.fishPlugins.sdkman-for-fish
    ];

    systemd.user.services.inferna-sdkman-init = {
      description = "Bootstrap SDKMAN! into ~/.sdkman";
      wantedBy = [ "default.target" ];
      unitConfig = {
        ConditionPathExists = "!%h/.sdkman/bin/sdkman-init.sh";
      };
      serviceConfig = {
        Type = "oneshot";
        ExecStart = "${sdkmanInit}/bin/inferna-sdkman-init";
      };
    };
  };
}
