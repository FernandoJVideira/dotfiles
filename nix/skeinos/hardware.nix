# For physical machines. The host sets hardware.facter.reportPath, from which NixOS picks microcode and drivers.
{ config, ... }:
{
  imports = [ ./nvidia.nix ];

  # NetworkManager owns DHCP; facter would start dhcpcd beside it.
  hardware.facter.detected.dhcp.enable = false;

  assertions = [
    {
      assertion = config.hardware.facter.enable;
      message = "SkeinOS on a physical machine needs a nixos-facter report: set hardware.facter.reportPath.";
    }
  ];
}
