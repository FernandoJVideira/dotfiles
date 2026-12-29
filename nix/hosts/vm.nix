{ lib, ... }:
{
  imports = [
    ../skeinos/base.nix
    ../skeinos/user.nix
    ../skeinos/profile.nix
    ../skeinos/hardware-vm.nix
  ];

  skein.profile = lib.mkDefault "minimal";
  # Install the public key in the guest's home directory at provisioning time.
  services.openssh = {
    enable = true;
    settings = {
      PermitRootLogin = "no";
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
    };
  };

  system.stateVersion = "26.11";
}
