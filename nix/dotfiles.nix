# Config files that Home Manager links into the home folder. They link to this checkout, not to a copy in
# /nix/store, so an edit in the repository works at once, without a switch.
{ config, osConfig, ... }:
let
  inherit (osConfig) skein; # this Mac's choices (options.nix)

  # The path is text on purpose: a real Nix path (./../common) would be copied to the store.
  link = file: config.lib.file.mkOutOfStoreSymlink "${skein.checkout}/${file}";
in
{
  # xdg.configFile."x" is ~/.config/x
  xdg.configFile."tmux/tmux.conf".source = link "common/.config/tmux/tmux.conf";
}
