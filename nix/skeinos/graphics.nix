# Which graphics card draws the desktop when the hardware report lists several.
{ config, lib, ... }:
let
  report = config.hardware.facter.report.hardware or { };
  # A card without a PCI address cannot be named, so it is left out.
  cards = builtins.filter (card: card ? sysfs_bus_id) (report.graphics_card or [ ]);
  addresses = map (card: card.sysfs_bus_id) cards;
  several = builtins.length cards > 1;
  inherit (config.skein.graphics) primary;

  choice =
    let
      # The cards with a screen. A screen on no listed card says nothing.
      lit = builtins.filter (
        card:
        builtins.any (screen: card ? index && (screen.attached_to or null) == card.index) (
          report.monitor or [ ]
        )
      ) cards;
      notNvidia = builtins.filter (card: (card.vendor.value or null) != 4318) cards; # 0x10de
      one = list: if builtins.length list == 1 then (builtins.head list).sysfs_bus_id else null;
    in
    if !several then
      one cards
    else if one lit != null then
      one lit
    else if (report.system.form_factor or null) == "laptop" then
      one notNvidia
    else
      null;

  list = lib.concatMapStrings (
    card:
    "${card.sysfs_bus_id} ${
      card.vendor.name or "unknown vendor"
    } ${card.vendor.hex or "?"}:${card.device.hex or "?"}"
    + lib.optionalString (card.sysfs_bus_id == primary) " (desktop)"
    + "\n"
  ) cards;

  # Aquamarine splits AQ_DRM_DEVICES at ":", which the /dev/dri/by-path names contain.
  name = address: "dri/skein-${builtins.replaceStrings [ ":" ] [ "-" ] address}";
  order = lib.partition (address: address == primary) addresses;
in
{
  options.skein.graphics.primary = lib.mkOption {
    type = lib.types.nullOr lib.types.str;
    default = choice;
    defaultText = lib.literalMD "chosen from the hardware report, `null` when it does not make the choice clear";
    example = "0000:00:02.0";
    description = "PCI address of the graphics card that draws the desktop.";
  };

  config = lib.mkMerge [
    (lib.mkIf (cards != [ ]) {
      environment.etc."skein/graphics".text = list;
      assertions = [
        {
          assertion = builtins.elem primary addresses;
          message = ''
            Which graphics card draws the desktop is unclear, or skein.graphics.primary names a card that is not in
            the hardware report. Set skein.graphics.primary to one of these addresses:
            ${list}'';
        }
      ];
    })
    (lib.mkIf several {
      services.udev.extraRules = lib.concatMapStrings (address: ''
        SUBSYSTEM=="drm", ENV{DEVTYPE}=="drm_minor", KERNEL=="card[0-9]*", KERNELS=="${address}", SYMLINK+="${name address}"
      '') addresses;
      # Hyprland ignores a card that is left out, so all are listed, the desktop's first.
      environment.sessionVariables.AQ_DRM_DEVICES = lib.concatMapStringsSep ":" (
        address: "/dev/${name address}"
      ) (order.right ++ order.wrong);
    })
  ];
}
