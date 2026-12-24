# The choices for this Mac. nix/options.nix lists the possible values.
{
  skein = {
    checkout = "/Users/fvideira/Developer/Personal/dotfiles";

    profile = "hybrid";

    # Nix also pins Homebrew itself, on a Mac that already had one too. The apps stay.
    takeOverHomebrew = true;

    ai.enable = true;
    ai.clients = [
      "claude-code"
      "herdr"
      "t3-code"
    ];
  };
}
