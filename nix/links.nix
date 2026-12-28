# Config files that Home Manager links into the home folder. They link to this checkout, not to a copy in
# /nix/store, so an edit in the repository works at once, without a switch.
{
  config,
  lib,
  checkout,
}:
let
  # The path is text on purpose: a real Nix path (./../common) would be copied to the store.
  link = file: config.lib.file.mkOutOfStoreSymlink "${checkout}/${file}";

  # Every file of a folder, each with its own link, so programs can keep other files next to them.
  # linkFolder "common" ".config/zsh" links common/.config/zsh/* to ~/.config/zsh/*.
  # A new file needs `git add` and a switch before its link exists.
  linkFolder =
    base: folder:
    let
      root = ../. + "/${base}";
      # /nix/store/.../common/.config/zsh/.zshrc -> .config/zsh/.zshrc
      relative = path: lib.removePrefix "${toString root}/" (toString path);
      files = map relative (lib.filesystem.listFilesRecursive (root + "/${folder}"));
    in
    lib.genAttrs files (file: {
      source = link "${base}/${file}";
    });
in
{
  inherit link linkFolder;
}
