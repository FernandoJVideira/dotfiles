# The user's own configuration (Home Manager): files in the home folder.
{ pkgs, ... }:
{
  # Which release's defaults to keep. Set once; not a version to bump on updates.
  home.stateVersion = "26.11";

  # Written to ~/.config/git/config.
  programs.git = {
    enable = true;
    package = null; # only the config for now; git itself still comes from macOS

    settings = {
      user.name = "FernandoJVideira";
      user.email = "03.pleaser-minster@icloud.com";

      alias.st = "status --short";

      # Log in to GitHub over HTTPS with gh. The empty entry clears helpers set elsewhere.
      # Nix replaces ${pkgs.gh} with gh's folder in /nix/store, so the path is right on any OS.
      credential."https://github.com".helper = [
        ""
        "!${pkgs.gh}/bin/gh auth git-credential"
      ];
      credential."https://gist.github.com".helper = [
        ""
        "!${pkgs.gh}/bin/gh auth git-credential"
      ];
    };
  };
}
