#!/usr/bin/env bash
# The hardware module for physical machines, on recorded and handwritten nixos-facter reports.
set -euo pipefail
cd "$(dirname "$0")/.."

# shellcheck disable=SC2016 # ${...} below is Nix, not shell
nix eval --impure --raw --expr '
  let
    flake = builtins.getFlake ("git+file://" + toString ./.);
    nixpkgs = flake.inputs.nixpkgs;
    inherit (nixpkgs) lib;
    hostWith = extra: (lib.nixosSystem {
      modules = [
        flake.nixosModules.default
        "${flake}/nix/skeinos/hardware.nix"
        {
          nixpkgs.hostPlatform = "x86_64-linux";
          boot.loader.systemd-boot.enable = true;
          fileSystems."/" = { device = "/dev/disk/by-label/nixos"; fsType = "ext4"; };
          system.stateVersion = "26.11";
        }
        extra
      ];
    }).config;
    path = report: "${flake}/tests/hardware/${report}.json";
    host = report: hostWith (lib.optionalAttrs (report != null) { hardware.facter.reportPath = path report; });
    amd = host "amd";
    intel = host "intel";
    vm = host "vm";
    bare = host null;
    turing = host "nvidia-turing";
    pascal = host "nvidia-pascal";
    kepler = host "nvidia-kepler";
    read = report: builtins.fromJSON (builtins.readFile (path report));
    together = reports: hostWith {
      hardware.facter.reportPath = builtins.toFile "together.json" (builtins.toJSON (lib.recursiveUpdate
        (read (builtins.head reports))
        { hardware.graphics_card = lib.concatMap (r: (read r).hardware.graphics_card) reports; }));
    };
    both = together [ "nvidia-turing" "nvidia-pascal" ];
    hybrid = together [ "intel" "nvidia-pascal" ];
    mesa = cfg: cfg.hardware.graphics.enable && lib.getName cfg.hardware.graphics.package == "mesa";
    intelVideo = cfg: builtins.any (p: lib.getName p == "intel-media-driver") cfg.hardware.graphics.extraPackages;
    driver = cfg: branch: open:
      cfg.hardware.nvidia.enabled && cfg.hardware.nvidia.branch == branch && cfg.hardware.nvidia.open == open;
    nvidiaName = lib.hasInfix "nvidia";
    oldCard = cfg: builtins.any (lib.hasInfix "too old for the packaged drivers") cfg.warnings;
    noNvidia = cfg:
      !cfg.hardware.nvidia.enabled
      && !(builtins.any (p: nvidiaName (lib.getName p)) cfg.boot.extraModulePackages)
      && !(builtins.any nvidiaName (cfg.nixpkgs.config.allowUnfreePackages or [ ]))
      && !(oldCard cfg);
    graphics32 = report: profile: (hostWith {
      hardware.facter.reportPath = path report;
      skein.profile = profile;
    }).hardware.graphics.enable32Bit;
    check = name: ok: if ok then "ok    ${name}\n" else throw "FAIL  ${name}";
    ucode = cfg: image: builtins.any (p: lib.hasSuffix image "${p}") cfg.boot.initrd.prepend;
    microcode = cfg: amdOn: intelOn:
      cfg.hardware.cpu.amd.updateMicrocode == amdOn
      && cfg.hardware.cpu.intel.updateMicrocode == intelOn
      && ucode cfg "amd-ucode.img" == amdOn
      && ucode cfg "intel-ucode.img" == intelOn;
    kvm = cfg: module: builtins.elem module cfg.boot.kernelModules;
    network = cfg: cfg.networking.networkmanager.enable && !(cfg.systemd.services ? dhcpcd);
    failed = cfg: map (a: a.message) (builtins.filter (a: !a.assertion) cfg.assertions);
  in
  lib.concatStrings [
    (check "AMD report: AMD microcode only, kvm-amd" (microcode amd true false && kvm amd "kvm-amd"))
    (check "Intel report: Intel microcode only, kvm-intel" (microcode intel false true && kvm intel "kvm-intel"))
    (check "VM report: no microcode" (microcode vm false false))
    (check "no report: the build is refused"
      (builtins.any (lib.hasInfix "needs a nixos-facter report") (failed bare)))
    (check "NetworkManager, no dhcpcd" (builtins.all network [ amd intel vm bare ]))
    (check "AMD system evaluates" (builtins.isString amd.system.build.toplevel.drvPath))
    (check "Intel system evaluates" (builtins.isString intel.system.build.toplevel.drvPath))
    (check "Turing card: stable driver, open modules, modesetting"
      (driver turing "stable" true && turing.hardware.nvidia.modesetting.enable))
    (check "Turing card: nvidia_drm loaded, nothing NVIDIA in the initrd"
      (builtins.elem "nvidia_drm" turing.boot.kernelModules
        && !(builtins.any nvidiaName turing.boot.initrd.kernelModules)))
    (check "Pascal card: 580 driver, closed modules" (driver pascal "legacy_580" false))
    (check "Turing and Pascal cards: 580 driver" (driver both "legacy_580" false))
    (check "Kepler card: no NVIDIA driver, with a warning" (!kepler.hardware.nvidia.enabled && oldCard kepler))
    (check "AMD, Intel and VM reports: nothing from NVIDIA" (builtins.all noNvidia [ amd intel vm ]))
    (check "Intel report: Mesa and Intel video decoding" (mesa intel && intelVideo intel))
    (check "AMD report: Mesa and firmware, no extra graphics package"
      (mesa amd && amd.hardware.enableRedistributableFirmware && amd.hardware.graphics.extraPackages == [ ]))
    (check "NVIDIA, AMD and VM reports: no Intel video decoding"
      (!(builtins.any intelVideo [ turing pascal amd vm ])))
    (check "Intel and Pascal cards: Intel video decoding and the 580 driver"
      (intelVideo hybrid && driver hybrid "legacy_580" false))
    (check "32-bit graphics in Gaming and Hybrid only"
      (builtins.all
        (report: map (graphics32 report) [ "gaming" "hybrid" "minimal" "work-development" ] == [ true true false false ])
        [ "nvidia-turing" "intel" "amd" ]))
    (check "stable is still driver 620; if not, check NVIDIA supported chips list again and adjust nix/skeinos/nvidia.nix"
      (lib.versions.major turing.boot.kernelPackages.nvidiaPackages.stable.version == "620"))
    (check "Turing system evaluates" (builtins.isString turing.system.build.toplevel.drvPath))
    (check "Pascal system evaluates" (builtins.isString pascal.system.build.toplevel.drvPath))
    (check "the VM output keeps facter off" (!flake.nixosConfigurations.vm.config.hardware.facter.enable))
  ]
'
