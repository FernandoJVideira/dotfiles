{ config, lib, ... }:
{
  imports = [
    ../ai-option.nix
    ./development.nix
    ./gaming.nix
  ];

  config.environment.etc."skein/selection".text =
    "${config.skein.profile} ${if config.skein.ai.enable then "on" else "off"}\n";

  options.skein.profile = lib.mkOption {
    type = lib.types.enum [ "minimal" "work-development" "gaming" "hybrid" ];
    default = "minimal";
    description = "Starting software profile for SkeinOS.";
  };

  options.skein.dotfiles.enable = lib.mkOption {
    type = lib.types.bool;
    default = false;
    description = "Use the Zsh and Fastfetch files of this repository instead of the ones Skein ships.";
  };
}
