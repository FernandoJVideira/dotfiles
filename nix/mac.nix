# The Mac itself (nix-darwin): settings that apply to every user of this machine.
{
  config,
  pkgs,
  lib,
  ...
}:
{
  imports = [
    ./options.nix
    ./homebrew.nix
    ./desktop.nix
    ./macos-settings.nix
    ./proton-pass.nix
  ];

  nixpkgs.hostPlatform = "aarch64-darwin";

  # Packages with a non-free licence are refused unless they are named here.
  nixpkgs.config.allowUnfreePredicate =
    pkg:
    lib.elem (lib.getName pkg) [
      "claude-code"
      "obsidian"
    ];

  # Which release's defaults to keep. Set once; not a version to bump on updates.
  system.stateVersion = 7;

  # The account Home Manager configures (see home.nix).
  users.users.fvideira.home = "/Users/fvideira";

  # The account that runs Homebrew during a switch.
  system.primaryUser = "fvideira";

  # Keep using Lix. Without this line nix-darwin would install plain Nix over it.
  nix.package = pkgs.lix;
  nix.settings.experimental-features = [
    "nix-command"
    "flakes"
  ];

  # What this system really is, for `skein-ai`; SkeinOS writes the same file.
  environment.etc."skein/selection".text =
    "${config.skein.profile} ${if config.skein.ai.enable then "on" else "off"}\n";

  # From the store and not from the checkout, because it runs as root.
  system.activationScripts.postActivation.text = lib.mkAfter ''
    /bin/bash -c 'source "$1" && shift && services_remove_old "$@"' services ${../lib/services.sh} \
      "$systemConfig" ${config.system.primaryUser} ${
        lib.escapeShellArg config.users.users.${config.system.primaryUser}.home
      } \
      || echo "warning: could not look for services of earlier systems" >&2
  '';

  # nix-darwin does not read /etc/paths.d, so the folders listed there are declared here.
  # mkAfter puts them last, after the system's own folders.
  environment.systemPath = lib.mkAfter [
    "/opt/homebrew/bin"
    "/Library/TeX/texbin"
    "/usr/local/share/dotnet"
  ];

  # Build tools such as Gradle read this to find Java.
  environment.variables = lib.mkIf config.skein.development {
    JAVA_HOME = "${pkgs.temurin-bin-27}";
  };

  # The Gitea server's public key, so that a new Mac refuses any other server that answers to its name. It is not
  # a secret. When the server gets a new key, change it here; until the next switch, ssh refuses to connect.
  programs.ssh.knownHosts."git.fernandovideira.com".publicKey =
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOdIM/8DdqVsQxuQfBYP39f1AaQViNhQMienVSW9BSPs";

  programs.zsh = {
    # Goes into /etc/zshenv: tells zsh that its config is in ~/.config/zsh.
    shellInit = ''
      export XDG_CONFIG_HOME="''${XDG_CONFIG_HOME:-$HOME/.config}"
      if [[ -d "$XDG_CONFIG_HOME/zsh" ]]; then
        export ZDOTDIR="$XDG_CONFIG_HOME/zsh"
      fi
    '';
    # macOS sets this fallback in the /etc/zprofile that nix-darwin replaces.
    loginShellInit = ''
      export LANG="''${LANG:-C.UTF-8}"
    '';
    # ~/.config/zsh already sets up completion and the prompt.
    enableGlobalCompInit = false;
    enableBashCompletion = false;
    promptInit = "";
  };
}
