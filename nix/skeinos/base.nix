{ lib, pkgs, ... }:
{
  options.skein.virtualBox = lib.mkEnableOption "VirtualBox display workarounds";
  config = {
    # NetworkManager owns DHCP and supplies nmcli and nmtui for Skein.
    networking.networkmanager.enable = true;
    hardware.bluetooth.enable = true;
    # Each generation can take about 70 MB of the boot partition, and a full one makes a switch fail.
    boot.loader.systemd-boot.configurationLimit = lib.mkDefault 10;

    services.pipewire = {
      enable = true;
      alsa.enable = true;
      pulse.enable = true;
    };
    security.rtkit.enable = true;

    environment.systemPackages = [ pkgs.git ];
    nix.settings.experimental-features = [
      "nix-command"
      "flakes"
    ];
  };
}
