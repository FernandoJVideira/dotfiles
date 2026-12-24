# Config files that Home Manager links into the home folder. They link to this checkout, not to a copy in
# /nix/store, so an edit in the repository works at once, without a switch.
{
  config,
  osConfig,
  lib,
  pkgs,
  ...
}:
let
  inherit (osConfig) skein; # this Mac's choices (options.nix)

  # The path is text on purpose: a real Nix path (./../common) would be copied to the store.
  link = file: config.lib.file.mkOutOfStoreSymlink "${skein.checkout}/${file}";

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
  # The names are paths in the home folder. mkMerge joins the sets into one.
  home.file = lib.mkMerge [
    { ".config/tmux/tmux.conf".source = link "common/.config/tmux/tmux.conf"; }

    # Zsh. The plugins, local.zsh and the history are not in the repository and stay untouched.
    { ".zshenv".source = link "common/.zshenv"; }
    (linkFolder "common" ".config/zsh")
    (linkFolder "macos" ".config/zsh")

    # Neovim. lazy.nvim updates lazy-lock.json through its link, and the theme writes lua/themes/ next to these.
    (linkFolder "common" ".config/nvim")

    # Kitty. Its colors are not here: kitty.conf includes the file that `theme` writes in ~/.config/skein.
    (linkFolder "macos" ".config/kitty")

    # The theme's hooks, templates and own themes. `theme` writes its result in ~/.config/skein/current.
    (linkFolder "common" ".config/skein")
    (linkFolder "macos" ".config/skein")

    # Fastfetch, which runs when a shell opens.
    (linkFolder "common" ".config/fastfetch")

    # The window manager and the bar. Nix runs the bar (desktop.nix); its colors come from `theme`.
    (linkFolder "macos" ".config/hyprspace")
    (linkFolder "macos" ".config/sketchybar")

    # Spotify's theme. spicetify-theme-sync writes color.ini next to it.
    (linkFolder "common" ".config/spicetify")

    # mkIf: only on a Mac that has the app. Herdr's config.toml is not here: herdr-theme-sync writes it.
    (lib.mkIf (lib.elem "herdr" skein.ai.clients) (linkFolder "common" ".config/herdr"))

    # Zed's keymap and theme template. settings.json is not a link: see zedSettings below.
    (lib.mkIf skein.development (
      removeAttrs (linkFolder "common" ".config/zed") [ ".config/zed/settings.json" ]
    ))

    # The `theme` command, the scripts its hooks run, and `hdev`. Other programs keep files here too.
    (linkFolder "common" ".local/bin")
    (linkFolder "macos" ".local/bin")

    # Hammerspoon, which shows the theme picker.
    (linkFolder "macos" ".hammerspoon")

    # SSH hosts whose keys come from Proton Pass. ~/.ssh/config itself is not here: it stays the user's.
    (linkFolder "common" ".ssh/config.d")

    # The instructions and skills that agents read. Turning the AI integration off removes these links, never
    # the files. A file of the user's own in the same place stops the switch instead of being replaced.
    (lib.mkIf skein.ai.enable (
      lib.mkMerge [
        (linkFolder "common" ".agents")
        { ".claude/CLAUDE.md".source = link "common/.claude/CLAUDE.md"; }
        (linkFolder "common" ".claude/agents")
        (linkFolder "common" ".claude/hooks")
        # evals/ holds a skill's test cases, which only this repository uses.
        (lib.filterAttrs (file: _: !lib.hasInfix "/evals/" file) (linkFolder "common" ".claude/skills"))
      ]
    ))
  ];

  # Claude's settings.json cannot be a link: Claude and Herdr write to it as well. So each switch adds our hooks
  # and settings to it, or takes them out when the AI integration is off. After the links, because the hooks
  # must exist first. A problem here is a warning and does not stop the switch.
  home.activation.claudeSettings = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    run env PATH="${lib.makeBinPath [ pkgs.jq ]}:$PATH" bash -c 'source "$1/lib/claude.sh" && claude_integration "$2"' \
      claude-settings ${lib.escapeShellArg skein.checkout} ${if skein.ai.enable then "on" else "off"} \
      || warnEcho "Claude's settings were not updated (see above)."
  '';

  # Zed writes SSH hosts and usernames into its settings.json. A link would put them in the checkout, and a build
  # copies the checkout to /nix/store, which every user can read. So a switch only creates the file when there is
  # none; `zed-settings-save` copies later changes back to the repository.
  home.activation.zedSettings = lib.mkIf skein.development (
    lib.hm.dag.entryAfter [ "linkGeneration" ] ''
      run bash -c 'source "$1/lib/zed.sh" && zed_create_settings' zed-settings ${lib.escapeShellArg skein.checkout} \
        || warnEcho "Zed's settings were not set up (see above)."
    ''
  );

  # ~/.ssh/config is the user's own file, so it is not a link either. A switch only makes sure that it reads
  # ~/.ssh/config.d, and saves a copy (config.pre-dotfiles) before the first change.
  home.activation.sshInclude = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    run bash -c 'source "$1/lib/ssh.sh" && ensure_ssh_include' ssh-include ${lib.escapeShellArg skein.checkout} \
      || warnEcho "~/.ssh/config was not updated (see above)."
  '';

  # Dank Mono is a paid font: it is in fonts/, which Git ignores, so Nix cannot see it, and it must not be
  # copied to /nix/store, which every user can read. This runs at each switch and copies it from the checkout.
  # The copy is marked as monospaced, because Kitty skips it otherwise.
  home.activation.licensedFonts = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    for font in ${lib.escapeShellArg skein.checkout}/fonts/*.ttf ${lib.escapeShellArg skein.checkout}/fonts/*.otf; do
      [[ -f $font ]] || continue
      target="$HOME/Library/Fonts/$(basename "$font")"
      copy="$(mktemp)"
      if [[ $(basename "$font") == DankMono* ]]; then
        ${pkgs.python3}/bin/python3 ${../lib/mark-monospaced.py} "$font" "$copy"
      else
        cp "$font" "$copy"
      fi
      if ! cmp -s "$copy" "$target"; then
        run mkdir -p "$HOME/Library/Fonts"
        run install -m 644 "$copy" "$target"
      fi
      rm -f "$copy"
    done
    # Kitty would use Menlo for a font that is missing, so then it gets a file that names another one.
    kittyFont="$HOME/.config/kitty/no-dank-mono.conf"
    # No `compgen` here: the bash that runs this does not have it.
    dankMono=("$HOME"/Library/Fonts/DankMono*)
    if [[ -e ''${dankMono[0]} ]]; then
      run rm -f "$kittyFont"
    else
      warnEcho "No Dank Mono in the checkout's fonts/ folder: JetBrainsMono Nerd Font is used instead."
      run install -m 644 ${pkgs.writeText "no-dank-mono.conf" "font_family JetBrainsMono Nerd Font Mono\n"} "$kittyFont"
    fi
  '';
}
