# For physical machines. The host sets hardware.facter.reportPath, from which NixOS picks microcode and drivers.
{
  config,
  lib,
  pkgs,
  ...
}:
{
  imports = [
    ./graphics.nix
    ./nvidia.nix
  ];

  # NetworkManager owns DHCP; facter would start dhcpcd beside it.
  hardware.facter.detected.dhcp.enable = false;

  # Mesa has no video decoding driver for Intel.
  hardware.graphics.extraPackages = lib.optional (builtins.any (
    card: (card.vendor.value or null) == 32902 # 0x8086, Intel
  ) (config.hardware.facter.report.hardware.graphics_card or [ ])) pkgs.intel-media-driver;

  assertions = [
    {
      assertion = config.hardware.facter.enable;
      message = "SkeinOS on a physical machine needs a nixos-facter report: set hardware.facter.reportPath.";
    }
  ];
}
