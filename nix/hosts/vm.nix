# VirtualBox guest with EFI, a SATA disk and Intel HD Audio.
{ pkgs, ... }:
{
  nixpkgs.hostPlatform = "x86_64-linux";
  boot.initrd.availableKernelModules = [
    "ahci"
    "sd_mod"
    "sr_mod"
  ];
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  fileSystems."/" = {
    device = "/dev/disk/by-label/nixos";
    fsType = "ext4";
  };
  fileSystems."/boot" = {
    device = "/dev/disk/by-label/ESP";
    fsType = "vfat";
    options = [ "umask=0077" ];
  };

  networking.useDHCP = true;
  # Read the HDA link position register. VirtualBox's DMA position buffer
  # stayed at zero during playback, leaving PipeWire waiting indefinitely.
  boot.extraModprobeConfig = "options snd_hda_intel position_fix=1";
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    pulse.enable = true;
  };
  security.rtkit.enable = true;

  # Install the public key in the guest's home directory at provisioning time.
  users.users.dev = {
    isNormalUser = true;
    extraGroups = [
      "wheel"
      "audio"
    ];
  };
  services.openssh = {
    enable = true;
    settings = {
      PermitRootLogin = "no";
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
    };
  };

  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    users.dev = { config, ... }: {
      imports = [ ../home-common.nix ];
      _module.args.checkout = "${config.home.homeDirectory}/Projects/dotfiles";
      home.packages = [
        pkgs.zsh
        pkgs.mise
      ];
    };
  };

  environment.systemPackages = [ pkgs.git ];
  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];
  system.stateVersion = "26.11";
}
