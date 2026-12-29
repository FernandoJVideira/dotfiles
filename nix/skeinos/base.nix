{ lib, pkgs, ... }:
{
  options.skein.virtualBox = lib.mkEnableOption "VirtualBox display workarounds";
  config = {
    # NetworkManager owns DHCP and supplies nmcli and nmtui for Skein.
    networking.networkmanager.enable = true;
    hardware.bluetooth.enable = true;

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
