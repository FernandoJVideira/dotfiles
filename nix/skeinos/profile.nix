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
    description = ''
      Use the Zsh, Fastfetch, tmux and Neovim files of this repository instead of the ones Skein ships.
      Before turning it on later, move ~/.config/nvim aside: Skein's copy is there, and the switch stops
      instead of overwriting it.
    '';
  };
}
