{ config, pkgs, ... }:
let
  agents = map (client: pkgs.skeinAgents.${client}) config.skein.ai.clients;
in
{
  programs.zsh = {
    enable = true;
    # Skein's Zsh settings run compinit and set the prompt themselves.
    enableGlobalCompInit = false;
    promptInit = "";
    # An account with no Zsh files gets a plain shell, not the questions for new users.
    shellInit = "zsh-newuser-install() { :; }";
  };
  users.defaultUserShell = pkgs.zsh;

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
        # Neovim builds tree-sitter parsers with a C compiler. Mason's stylua binary does not run on NixOS.
        pkgs.gcc
        pkgs.stylua
      ]
      ++ agents;
    };
  };
}
