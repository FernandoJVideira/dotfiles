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
    host = report: (lib.nixosSystem {
      modules = [
        flake.nixosModules.default
        "${flake}/nix/skeinos/hardware.nix"
        {
          nixpkgs.hostPlatform = "x86_64-linux";
          boot.loader.systemd-boot.enable = true;
          fileSystems."/" = { device = "/dev/disk/by-label/nixos"; fsType = "ext4"; };
          system.stateVersion = "26.11";
        }
        (lib.optionalAttrs (report != null) {
          hardware.facter.reportPath = "${flake}/tests/hardware/${report}.json";
        })
      ];
    }).config;
    amd = host "amd";
    intel = host "intel";
    vm = host "vm";
    bare = host null;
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
    (check "the VM output keeps facter off" (!flake.nixosConfigurations.vm.config.hardware.facter.enable))
  ]
'
