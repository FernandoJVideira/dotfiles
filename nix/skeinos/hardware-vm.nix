# VirtualBox guest with EFI, a SATA disk and Intel HD Audio.
{
  skein.virtualBox = true;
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

  # Read the HDA link position register. VirtualBox's DMA position buffer
  # stayed at zero during playback, leaving PipeWire waiting indefinitely.
  boot.extraModprobeConfig = "options snd_hda_intel position_fix=1";
  boot.initrd.kernelModules = [ "vmwgfx" ];
}
