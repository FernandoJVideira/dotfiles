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
    written = report: { hardware.facter.reportPath = builtins.toFile "report.json" (builtins.toJSON report); };
    variant = report: hostWith (written report);
    combined = reports: lib.recursiveUpdate (read (builtins.head reports))
      { hardware.graphics_card = lib.concatMap (r: (read r).hardware.graphics_card) reports; };
    together = reports: variant (combined reports);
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
    cardsOf = report: report.hardware.graphics_card;
    screens = cards: report: lib.recursiveUpdate report
      { hardware.monitor = map (card: { attached_to = card.index; }) cards; };
    laptop = report: lib.recursiveUpdate report { hardware.system.form_factor = "laptop"; };

    # The recorded laptop: NVIDIA listed first, its one screen on the Intel card.
    recorded = read "laptop-intel-nvidia";
    recordedNvidia = builtins.head (cardsOf recorded);
    recordedIntel = builtins.elemAt (cardsOf recorded) 1;
    notebook = host "laptop-intel-nvidia";
    external = variant (screens [ recordedIntel recordedNvidia ] recorded);

    pair = combined [ "intel" "nvidia-pascal" ];
    pairIntel = builtins.head (cardsOf pair);
    pairNvidia = builtins.elemAt (cardsOf pair) 1;
    onNvidia = variant (screens [ pairNvidia pairNvidia ] pair);
    noScreens = variant pair;
    onBoth = variant (screens (cardsOf pair) pair);
    chosen = address: hostWith (written pair // { skein.graphics.primary = address; });

    amdLaptop = variant (laptop (combined [ "nvidia-pascal" "amd" ]));
    amdCard = builtins.head (cardsOf (read "amd"));
    twoAmd = lib.recursiveUpdate (read "amd")
      { hardware.graphics_card = [ amdCard (amdCard // { index = 20; sysfs_bus_id = "0000:04:00.0"; }) ]; };
    twoAmdChosen = hostWith (written twoAmd // { skein.graphics.primary = "0000:04:00.0"; });

    highBus = variant (laptop (lib.recursiveUpdate pair
      { hardware.graphics_card = [ pairIntel (pairNvidia // { sysfs_bus_id = "0000:0a:00.0"; }) ]; }));

    devices = cfg: cfg.environment.sessionVariables.AQ_DRM_DEVICES or null;
    offload = cfg:
      cfg.hardware.nvidia.prime.offload.enable
      && cfg.hardware.nvidia.prime.offload.enableOffloadCmd
      && builtins.any (p: lib.getName p == "nvidia-offload") cfg.environment.systemPackages;
    noOffload = cfg:
      !cfg.hardware.nvidia.prime.offload.enable
      && !(builtins.any (p: lib.getName p == "nvidia-offload") cfg.environment.systemPackages);
    busIds = cfg: nvidia: intel: amdgpu:
      let prime = cfg.hardware.nvidia.prime;
      in prime.nvidiaBusId == nvidia && prime.intelBusId == intel && prime.amdgpuBusId == amdgpu;
    refused = cfg: addresses:
      let messages = builtins.filter (lib.hasInfix "skein.graphics.primary") (failed cfg);
      in builtins.length messages == 1
        && builtins.all (a: lib.hasInfix a (builtins.head messages)) addresses;
    pairAddresses = [ "0000:00:02.0" "0000:02:00.0" ];

    greeter = cfg: cfg.services.greetd.settings.default_session.command;
    hypr = cfg: cfg.home-manager.users.dev.xdg.configFile.hypr.source;
    keys = xkb: hostWith { hardware.facter.reportPath = path "intel"; services.xserver.xkb = xkb; };
    portuguese = keys { layout = "pt"; };
    variantKeys = keys { layout = "pt"; variant = "nodeadkeys"; };
    has = text: lib.hasInfix text;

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
    (check "video memory is kept over a suspend with a supported NVIDIA card only"
      (builtins.all (cfg: cfg.hardware.nvidia.powerManagement.enable) [ turing pascal ]
        && !(builtins.any (cfg: cfg.hardware.nvidia.powerManagement.enable) [ intel amd kepler ])))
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
    (check "Recorded laptop: Intel draws the desktop, NVIDIA stays listed"
      (notebook.skein.graphics.primary == "0000:00:02.0"
        && devices notebook == "/dev/dri/skein-0000-00-02.0:/dev/dri/skein-0000-01-00.0"))
    (check "Recorded laptop: nvidia-offload with both bus IDs"
      (offload notebook && busIds notebook "PCI:1@0:0:0" "PCI:0@0:2:0" ""))
    (check "Recorded laptop: nothing refused, system evaluates"
      (failed notebook == [ ] && builtins.isString notebook.system.build.toplevel.drvPath))
    (check "Recorded laptop: one udev name per card"
      (lib.hasInfix (lib.concatMapStrings (card:
          "SUBSYSTEM==\"drm\", ENV{DEVTYPE}==\"drm_minor\", KERNEL==\"card[0-9]*\", "
          + "KERNELS==\"0000:${card}\", SYMLINK+=\"dri/skein-0000-${builtins.replaceStrings [ ":" ] [ "-" ] card}\"\n")
          [ "01:00.0" "00:02.0" ])
        notebook.services.udev.extraRules))
    (check "Recorded laptop: the cards are listed, the desktop one marked"
      (notebook.environment.etc."skein/graphics".text
        == "0000:01:00.0 nVidia Corporation 10de:1c8c\n0000:00:02.0 Intel Corporation 8086:3e9b (desktop)\n"))
    (check "Laptop with a monitor on NVIDIA too: the same choice"
      (devices external == devices notebook && offload external && failed external == [ ]))
    (check "Desktop with all screens on NVIDIA: NVIDIA chosen, no offload"
      (onNvidia.skein.graphics.primary == "0000:02:00.0"
        && devices onNvidia == "/dev/dri/skein-0000-02-00.0:/dev/dri/skein-0000-00-02.0"
        && noOffload onNvidia && failed onNvidia == [ ]))
    (check "Desktop without screens, or with screens on both: refused, both cards named"
      (builtins.all (cfg: cfg.skein.graphics.primary == null && refused cfg pairAddresses) [ noScreens onBoth ]))
    (check "The host names the card: accepted"
      (failed (chosen "0000:00:02.0") == [ ] && offload (chosen "0000:00:02.0")))
    (check "The host names an unknown card: refused" (refused (chosen "0000:09:00.0") pairAddresses))
    (check "One card, the host names an unknown one: refused"
      (refused (hostWith { hardware.facter.reportPath = path "intel"; skein.graphics.primary = "0000:09:00.0"; })
        [ "0000:00:02.0" ]))
    (check "AMD and NVIDIA laptop: AMD chosen, offload from it"
      (amdLaptop.skein.graphics.primary == "0000:03:00.0"
        && offload amdLaptop && busIds amdLaptop "PCI:2@0:0:0" "" "PCI:3@0:0:0" && failed amdLaptop == [ ]))
    (check "Two AMD cards: refused until one is chosen, nothing from NVIDIA"
      (refused (variant twoAmd) [ "0000:03:00.0" "0000:04:00.0" ]
        && failed twoAmdChosen == [ ] && noNvidia twoAmdChosen && noOffload twoAmdChosen
        && devices twoAmdChosen == "/dev/dri/skein-0000-04-00.0:/dev/dri/skein-0000-03-00.0"))
    (check "A bus above 9 is converted to decimal" (highBus.hardware.nvidia.prime.nvidiaBusId == "PCI:10@0:0:0"))
    (check "Keyboard pt: the login screen and Hyprland have it, no variant"
      (has "XKB_DEFAULT_LAYOUT=pt " (greeter portuguese) && !(has "XKB_DEFAULT_VARIANT" (greeter portuguese))
        && has "kb_layout = \"pt\"," (hypr portuguese).buildCommand
        && !(has "kb_variant" (hypr portuguese).buildCommand)))
    (check "Keyboard variant: both carry it"
      (has "XKB_DEFAULT_LAYOUT=pt XKB_DEFAULT_VARIANT=nodeadkeys " (greeter variantKeys)
        && has "kb_layout = \"pt\"," (hypr variantKeys).buildCommand
        && has "kb_variant = \"nodeadkeys\"," (hypr variantKeys).buildCommand))
    (check "Default keyboard: nothing passed, the Hyprland folder is left alone"
      (!(has "XKB_DEFAULT" (greeter intel)) && builtins.isString (hypr intel)
        && lib.hasSuffix "/share/skein/config/hypr" (hypr intel)))
    (check "One card: no card order, udev name or offload"
      (builtins.all (cfg: devices cfg == null && !(lib.hasInfix "skein-" cfg.services.udev.extraRules) && noOffload cfg)
        [ intel amd turing ]))
  ]
'
