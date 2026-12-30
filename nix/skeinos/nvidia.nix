# The NVIDIA driver for the cards in the hardware report. Without an NVIDIA card nothing here applies.
{ config, lib, ... }:
let
  cards =
    builtins.filter (card: (card.vendor.value or null) == 4318) # 0x10de, NVIDIA
      (config.hardware.facter.report.hardware.graphics_card or [ ]);
  ids = map (card: card.device.value or 0) cards;
  # PCI device IDs from NVIDIA's supported chips list, checked against driver 620:
  # https://download.nvidia.com/XFree86/Linux-x86_64/620.73.04/README/supportedchips.html
  # 1E00 and up (Turing) use the stable driver, 1340 to 1DFF (Maxwell to Volta) the 580 series.
  supported = builtins.filter (id: id >= 4928) ids; # 0x1340
  modern = builtins.all (id: id >= 7680) supported; # 0x1E00
in
{
  config = lib.mkMerge [
    (lib.mkIf (supported != [ ]) {
      services.xserver.videoDrivers = [ "nvidia" ];
      hardware.nvidia.branch = lib.mkDefault (if modern then "stable" else "legacy_580");
      hardware.nvidia.open = lib.mkDefault modern;
      # facter would load the report's modules early, and those can include nvidiafb, which conflicts.
      hardware.facter.detected.boot.graphics.kernelModules = [ ];
      # NixOS only lists the modules itself with an X server. nvidia_drm pulls in the others.
      boot.kernelModules = [ "nvidia_drm" ];
      nixpkgs.config.allowUnfreePackages = [
        "nvidia-x11"
        "nvidia-kernel-modules"
        "nvidia-settings"
      ];
    })
    {
      warnings = lib.optional (builtins.any (id: id < 4928) ids) ''
        An NVIDIA card in the hardware report is too old for the packaged drivers SkeinOS selects. It uses nouveau
        only when no supported NVIDIA card is present; otherwise nouveau is blacklisted and the old card is not used.
      '';
    }
  ];
}
