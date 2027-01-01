# Home Manager configuration shared by the Mac and the NixOS VM.
{
  config,
  checkout,
  lib,
  osConfig,
  pkgs,
  ...
}:
let
  inherit (import ./links.nix { inherit config lib checkout; }) link linkFolder;
in
{
  # Keep the original release defaults when upgrading Home Manager.
  home.stateVersion = "26.11";

  programs.git = {
    enable = true;
    package = null; # Each host already supplies Git.
    settings.alias.st = "status --short";
  };

  home.packages = [
    pkgs.starship
    pkgs.tmux
    pkgs.fzf
    pkgs.bat
    pkgs.eza
    pkgs.fastfetch
    pkgs.fd
    pkgs.ripgrep
    pkgs.zoxide
    pkgs.btop
    pkgs.gnupg
    pkgs.cmatrix
    pkgs.neovim
    pkgs.tree-sitter # nvim-treesitter builds its parsers with this
  ];

  # Link files individually so plugins and generated files can live beside them.
  home.file = lib.mkMerge [
    { ".config/tmux/tmux.conf".source = link "common/.config/tmux/tmux.conf"; }
    # Only SkeinOS can turn these off (skein.dotfiles.enable), to use Skein's Zsh and Fastfetch files.
    (lib.mkIf (osConfig.skein.dotfiles.enable or true) (
      lib.mkMerge [
        { ".zshenv".source = link "common/.zshenv"; }
        (removeAttrs (linkFolder "common" ".config/zsh") [ ".config/zsh/.zprofile" ])
        (linkFolder "common" ".config/fastfetch")
      ]
    ))
    (linkFolder "common" ".config/nvim")
  ];
}
