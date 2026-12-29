{ lib, ... }:
{
  imports = [
    ../ai-option.nix
    ./development.nix
    ./gaming.nix
  ];

  options.skein.profile = lib.mkOption {
    type = lib.types.enum [ "minimal" "work-development" "gaming" "hybrid" ];
    default = "minimal";
    description = "Starting software profile for SkeinOS.";
  };
}
