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

  # On-demand rendering, when an Intel or AMD card draws the desktop.
  offloadCards = builtins.filter (
    card: card ? sysfs_bus_id && (card.device.value or 0) >= 4928
  ) cards;
  primary = lib.findFirst (card: (card.sysfs_bus_id or null) == config.skein.graphics.primary) { } (
    config.hardware.facter.report.hardware.graphics_card or [ ]
  );
  primaryVendor = primary.vendor.value or null;
  # The report writes addresses in hexadecimal, NixOS wants decimal.
  busId =
    card:
    let
      part = map (hex: toString (lib.fromHexString hex)) (
        builtins.match "(.+):(.+):(.+)[.](.+)" card.sysfs_bus_id
      );
      at = builtins.elemAt part;
    in
    "PCI:${at 1}@${at 0}:${at 2}:${at 3}";
in
{
  config = lib.mkMerge [
    (lib.mkIf (supported != [ ]) {
      services.xserver.videoDrivers = [ "nvidia" ];
      hardware.nvidia.branch = lib.mkDefault (if modern then "stable" else "legacy_580");
      hardware.nvidia.open = lib.mkDefault modern;
      # Without it the card loses its video memory in a suspend, and its outputs stay black afterwards.
      hardware.nvidia.powerManagement.enable = lib.mkDefault true;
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
    (lib.mkIf
      (
        offloadCards != [ ]
        && builtins.elem primaryVendor [
          32902 # 0x8086, Intel
          4098 # 0x1002, AMD
        ]
      )
      {
        hardware.nvidia.prime = {
          # NixOS has its own default for this; 900 beats it and a host's plain value still wins.
          offload.enable = lib.mkOverride 900 true;
          offload.enableOffloadCmd = lib.mkDefault config.hardware.nvidia.prime.offload.enable;
          nvidiaBusId = busId (builtins.head offloadCards);
          intelBusId = lib.mkIf (primaryVendor == 32902) (busId primary);
          amdgpuBusId = lib.mkIf (primaryVendor == 4098) (busId primary);
        };
      }
    )
    {
      warnings = lib.optional (builtins.any (id: id < 4928) ids) ''
        An NVIDIA card in the hardware report is too old for the packaged drivers SkeinOS selects. It uses nouveau
        only when no supported NVIDIA card is present; otherwise nouveau is blacklisted and the old card is not used.
      '';
    }
  ];
}
