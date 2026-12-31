{ config, pkgs, ... }:
let
  agents = map (client: pkgs.skeinAgents.${client}) config.skein.ai.clients;
in
{
  users.users.dev = {
    isNormalUser = true;
    extraGroups = [
      "wheel"
      "audio"
      "networkmanager"
    ];
  };

  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    users.dev = { config, ... }: {
      imports = [ ../home-common.nix ];
      _module.args.checkout = "${config.home.homeDirectory}/Projects/dotfiles";
      home.packages = [
        pkgs.zsh
        pkgs.mise
      ]
      ++ agents;
    };
  };
}
