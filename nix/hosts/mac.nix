# The choices for this Mac. nix/options.nix lists the possible values.
{
  # The profile, the AI integration and the agent apps are in mac.json, which `skein-ai` writes.
  imports = [ { skein = builtins.fromJSON (builtins.readFile ./mac.json); } ];

  skein = {
    checkout = "/Users/fvideira/Developer/Personal/dotfiles";

    # Nix also pins Homebrew itself, on a Mac that already had one too. The apps stay.
    takeOverHomebrew = true;
  };
}
