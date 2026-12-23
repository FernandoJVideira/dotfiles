# The user's own configuration (Home Manager): files in the home folder.
{ pkgs, ... }:
{
  # Which release's defaults to keep. Set once; not a version to bump on updates.
  home.stateVersion = "26.11";

  home.packages = [
    pkgs.starship
    pkgs.tmux
    pkgs.fzf
    pkgs.bat
    pkgs.eza
    pkgs.fastfetch
    pkgs.fd
    pkgs.pngpaste
    pkgs.ripgrep
    pkgs.shellcheck
    pkgs.zoxide
    pkgs.btop
    pkgs.gum # the `theme` command falls back to it when fzf is missing
    pkgs.libwebp # cwebp, the WebP encoder
    pkgs.mpv
    pkgs.ani-cli # plays with mpv
    pkgs.gnupg
    pkgs.mole-cleaner # `mo`, disk cleanup; pkgs.mole is an unrelated SSH tool
    pkgs.cmatrix
    pkgs.mise # only for projects that pin versions in their own mise.toml

    # Apps. Home Manager copies them to ~/Applications/Home Manager Apps.
    pkgs.kitty # its config stays in macos/.config/kitty, next to the theme colors it includes
    pkgs.element-desktop # Matrix chat
    pkgs.obsidian # the Brain vault (docs/brain.md)

    # Languages
    pkgs.go
    pkgs.nodejs_26
    pkgs.pnpm
    pkgs.dotnet-sdk_10
    pkgs.temurin-bin-27

    # Development tools
    pkgs.claude-code
    pkgs.herdr
    pkgs.neovim
    pkgs.tree-sitter # nvim-treesitter builds its parsers with this
    pkgs.gh
    pkgs.just
    pkgs.cloudflared
    pkgs.go-migrate
    pkgs.air
    pkgs.mockgen
    pkgs.sqlc
    pkgs.protobuf # protoc
    pkgs.nsis # makensis, for Windows installers
    pkgs.tea # Gitea

    # Language servers for Claude Code
    pkgs.gopls
    pkgs.typescript-language-server
    pkgs.typescript
  ];

  # macOS looks for JDKs in this folder, so `/usr/libexec/java_home -v 17` finds the older one.
  # Only 27 is in home.packages: both have a `java` command, and one folder can hold only one.
  home.file."Library/Java/JavaVirtualMachines/temurin-27.jdk".source =
    "${pkgs.temurin-bin-27}/Library/Java/JavaVirtualMachines/temurin-27.jdk";
  home.file."Library/Java/JavaVirtualMachines/temurin-17.jdk".source =
    "${pkgs.temurin-bin-17}/Library/Java/JavaVirtualMachines/temurin-17.jdk";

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
