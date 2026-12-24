# The choices a Mac makes, declared as options of our own. nix/hosts/ sets them; the other files read them.
# The profile, the AI integration and the agent apps are independent: none of them implies another.
{ config, lib, ... }:
let
  inherit (lib) mkOption types;
  cfg = config.skein;
in
{
  options.skein = {
    checkout = mkOption {
      type = types.str;
      example = "/Users/me/dotfiles";
      description = "Where this repository is on the Mac. The linked config files point into it.";
    };

    profile = mkOption {
      type = types.enum [
        "minimal"
        "work-development"
        "hybrid"
        "gaming"
      ];
      default = "minimal";
      description = "Which groups of packages and apps to install. Hybrid is work-development plus gaming.";
    };

    ai.enable = mkOption {
      type = types.bool;
      default = false;
      description = "The AI integration: what connects agents to this setup. Installs no agent.";
    };

    ai.clients = mkOption {
      type = types.listOf (
        types.enum [
          "claude-code"
          "herdr"
          "t3-code"
        ]
      );
      default = [ ];
      description = "Agent apps to install. Turning ai.enable off leaves them installed.";
    };

    takeOverHomebrew = mkOption {
      type = types.bool;
      default = false;
      description = ''
        Whether a switch may replace a Homebrew that is already there with the pinned one. Its apps stay. Going back
        to an older system does not undo it. A Mac without Homebrew gets the pinned one either way.
      '';
    };

    # Worked out from the profile, so that no other file has to know the profile names.
    development = mkOption {
      type = types.bool;
      readOnly = true;
      description = "Whether the profile includes the development group.";
    };
    gaming = mkOption {
      type = types.bool;
      readOnly = true;
      description = "Whether the profile includes the gaming group.";
    };
  };

  config.skein = {
    development = lib.elem cfg.profile [
      "work-development"
      "hybrid"
    ];
    gaming = lib.elem cfg.profile [
      "gaming"
      "hybrid"
    ];
  };
}
