{ config, lib, pkgs, ... }:
{
  options.skein.gaming.enable = lib.mkEnableOption "the SkeinOS gaming tools" // {
    default = lib.elem config.skein.profile [ "gaming" "hybrid" ];
    defaultText = lib.literalExpression ''builtins.elem config.skein.profile [ "gaming" "hybrid" ]'';
  };

  config = lib.mkIf config.skein.gaming.enable {
    nixpkgs.config.allowUnfreePackages = [
      "steam"
      "steam-unwrapped"
      "discord"
      "discord-unwrapped"
    ];

    # Steam enables controller rules, 32-bit graphics and PipeWire ALSA.
    programs.steam = {
      enable = true;
      extraCompatPackages = [ pkgs.proton-ge-bin ];
    };
    programs.gamescope.enable = true;
    programs.gamemode.enable = true;
    users.users.dev.extraGroups = [ "gamemode" ];

    environment.systemPackages = with pkgs; [
      heroic
      lutris
      mangohud
      discord
    ];
  };
}
