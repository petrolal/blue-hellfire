# This machine's host definition -- single source of truth, together with
# ./abatedouro-de-anoes-PC-hardware-configuration.nix. /etc/nixos is just a
# symlink into this repo's nixos/ directory; nothing is generated there.
# Routine updates: cd /home/petrolal/inferna-dotfiles && git pull && inferna-rebuild
{
  hostname = "abatedouro-de-anoes-PC";
  hardwareConfig = ./abatedouro-de-anoes-PC-hardware-configuration.nix;
  extraModules = [
    {
      system.stateVersion = "26.05";

      dotfiles = {
        username = "petrolal";
        userDescription = "Petrola Lucas";
        repoPath = "/home/petrolal/inferna-dotfiles";
        flakePath = "/home/petrolal/inferna-dotfiles/nixos";
        wheelNeedsPassword = false;

        bootloader = "systemd-boot";
        timeZone = "America/Sao_Paulo";
        consoleKeyMap = "us-acentos";

        gpu.vendor = "hybrid-intel-nvidia";
        nvidia = {
          enable = true;
          open = true;
          cudaCapabilities = [ "8.9" ];
          prime = {
            enable = true;
            intelBusId = "PCI:0:2:0";
            nvidiaBusId = "PCI:1:0:0";
          };
        };

        gaming.enable = true;
        ollama.enable = true;
        jupyter.enable = true;
        development.enable = true;
        containers.enable = true;
        antigravity.enable = true;

        packages = {
          devExtras.enable = true;
          creative3d.enable = true;
          dailyApps.enable = true;
        };
      };
    }
  ];
}
