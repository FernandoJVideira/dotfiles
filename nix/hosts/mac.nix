# The choices for this Mac. nix/options.nix lists the possible values.
{
  skein = {
    checkout = "/Users/fvideira/Developer/Personal/dotfiles";

    profile = "hybrid";

    ai.enable = true;
    ai.clients = [
      "claude-code"
      "herdr"
      "t3-code"
    ];
  };
}
