# The choices for this Mac. nix/options.nix lists the possible values.
{
  skein = {
    profile = "hybrid";

    ai.enable = true;
    ai.clients = [
      "claude-code"
      "herdr"
      "t3-code"
    ];
  };
}
