# The user's own configuration (Home Manager): files in the home folder.
{
  pkgs,
  lib,
  osConfig, # the nix-darwin configuration this one is part of
  ...
}:
let
  inherit (osConfig) skein; # this Mac's choices (options.nix)

  # Nix's Claude Code trusts only the certificates of macOS itself plus those in NIX_SSL_CERT_FILE. A shell sets
  # that variable, but an app opened from the Dock (T3 Code) does not, and then Claude cannot reach its API. This
  # wrapper adds the certificates that come with Claude, which is also what Claude does outside Nix.
  claude-code = pkgs.symlinkJoin {
    inherit (pkgs.claude-code) pname version;
    paths = [ pkgs.claude-code ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = "wrapProgram $out/bin/claude --set-default CLAUDE_CODE_CERT_STORE bundled,system";
  };
in
{
  imports = [ ./dotfiles.nix ];

  # Which release's defaults to keep. Set once; not a version to bump on updates.
  home.stateVersion = "26.11";

  home.packages = [
    # Every profile
    pkgs.starship
    pkgs.tmux
    pkgs.fzf
    pkgs.bat
    pkgs.eza
    pkgs.fastfetch
    pkgs.fd
    pkgs.pngpaste
    pkgs.ripgrep
    pkgs.zoxide
    pkgs.btop
    pkgs.gum # the `theme` command falls back to it when fzf is missing
    pkgs.spicetify-cli # Spotify's colors; spicetify-theme-sync runs it
    pkgs.mpv
    pkgs.ani-cli # plays with mpv
    pkgs.gnupg
    pkgs.mole-cleaner # `mo`, disk cleanup; pkgs.mole is an unrelated SSH tool
    pkgs.cmatrix
    pkgs.neovim
    pkgs.tree-sitter # nvim-treesitter builds its parsers with this

    # Apps. Home Manager copies them to ~/Applications/Home Manager Apps.
    pkgs.kitty # its config: dotfiles.nix
    pkgs.element-desktop # Matrix chat
    pkgs.obsidian # the Brain vault (docs/brain.md)
  ]
  ++ lib.optionals skein.development [
    # Languages
    pkgs.go
    pkgs.nodejs_26
    pkgs.pnpm
    pkgs.dotnet-sdk_10
    pkgs.temurin-bin-27
    pkgs.mise # only for projects that pin versions in their own mise.toml

    # Development tools
    pkgs.gh
    pkgs.just
    pkgs.shellcheck
    pkgs.cloudflared
    pkgs.go-migrate
    pkgs.air
    pkgs.mockgen
    pkgs.sqlc
    pkgs.protobuf # protoc
    # For Go projects without a mise.toml of their own, which pins these per project.
    pkgs.go-swag # swag
    pkgs.golangci-lint
    pkgs.gofumpt
    pkgs.protoc-gen-go
    pkgs.protoc-gen-go-grpc
    pkgs.grpc-gateway # protoc-gen-grpc-gateway and protoc-gen-openapiv2
    pkgs.statik
    pkgs.nsis # makensis, for Windows installers
    pkgs.tea # Gitea
    pkgs.libwebp # cwebp, the WebP encoder
    (pkgs.callPackage ./laravel-cli.nix { }) # `laravel`
  ]
  # The AI integration: the `brain` command for the notes vault, and `skein-core`, which starts agents with matching notes.
  ++ lib.optionals skein.ai.enable [
    (pkgs.callPackage ./brain.nix { })
    pkgs.skein-core # built from the Skein repository (flake.nix)
  ]
  # Agent apps. T3 Code is a Homebrew app (homebrew.nix).
  ++ lib.optional (lib.elem "claude-code" skein.ai.clients) claude-code
  ++ lib.optional (lib.elem "herdr" skein.ai.clients) pkgs.herdr
  # Language servers for Claude Code; Neovim installs its own.
  ++ lib.optionals (skein.ai.enable && skein.development) [
    pkgs.gopls
    pkgs.typescript-language-server
    pkgs.typescript
  ];

  # macOS looks for JDKs in this folder, so `/usr/libexec/java_home -v 17` finds the older one.
  # Only 27 is in home.packages: both have a `java` command, and one folder can hold only one.
  home.file."Library/Java/JavaVirtualMachines/temurin-27.jdk" = lib.mkIf skein.development {
    source = "${pkgs.temurin-bin-27}/Library/Java/JavaVirtualMachines/temurin-27.jdk";
  };
  home.file."Library/Java/JavaVirtualMachines/temurin-17.jdk" = lib.mkIf skein.development {
    source = "${pkgs.temurin-bin-17}/Library/Java/JavaVirtualMachines/temurin-17.jdk";
  };

  # Which window gpg opens to ask for a passphrase. The keys stay in ~/.gnupg, outside Nix.
  home.file.".gnupg/gpg-agent.conf".text = ''
    pinentry-program ${pkgs.pinentry_mac}/bin/pinentry-mac
  '';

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
