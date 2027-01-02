# The owner's additions to SkeinOS. A flake that has this repository as an input (with `flake = false`) imports
# "${dotfiles}/nix/nixos.nix" next to SkeinOS's own module.
{ config, lib, ... }:
let
  ai = config.skein.ai.enable;
  personal = ../linux/personal;
  # brain and sync need the `brain` command and the notes vault, which SkeinOS does not have.
  sharedSkills = removeAttrs (lib.filterAttrs (_: type: type == "directory")
    (builtins.readDir ../common/.agents/skills)) [ "brain" "sync" ];
  # One link per folder: Codex skips a linked SKILL.md.
  sharedLinks = lib.concatMap (dir: map (name: {
    name = "${dir}/${name}";
    value.source = ../common/.agents/skills + "/${name}";
  }) (builtins.attrNames sharedSkills)) [ ".agents/skills" ".claude/skills" ];
in
{
  # The shortcuts Skein leaves out for new computers, which this repository's owner uses.
  skein.hyprland.extraBindings = ''
    require("default.hypr.bindings.extra")

    o.bind("SUPER + SHIFT + M", "Google Maps", { webapp = "https://maps.google.com/", focus = true })
    o.bind("SUPER + SHIFT + A", "ChatGPT", { webapp = "https://chatgpt.com" })
    o.bind("SUPER + SHIFT + ALT + A", "Grok", { webapp = "https://grok.com" })
    o.bind("SUPER + SHIFT + Y", "YouTube", { webapp = "https://youtube.com/" })
  '';

  home-manager.users.${config.skein.user.name} = { lib, pkgs, ... }: {
    home.file = lib.mkMerge [
      (builtins.listToAttrs (map (file: {
        name = lib.removePrefix "${toString personal}/" (toString file);
        value.source = file;
      }) (lib.filesystem.listFilesRecursive personal)))
      { ".config/nvim/lua/plugins/claude.lua".source = ../common/.config/nvim/lua/plugins/claude.lua; }
      (lib.mkIf ai ({
        ".agents/AGENTS.md".source = ../common/.agents/AGENTS.md;
        # Codex reads only its own AGENTS.md.
        ".codex/AGENTS.md".source = ../common/.agents/AGENTS.md;
        ".claude/CLAUDE.md".source = ../common/.claude/CLAUDE.md;
        ".claude/agents/worker.md".source = ../common/.claude/agents/worker.md;
      } // builtins.listToAttrs sharedLinks))
    ];

    # Before Skein's own copy of its icon, which is made only where there is no picture yet.
    home.activation.dotfilesLogo = lib.hm.dag.entryBetween [ "skeinAboutLogo" ] [ "linkGeneration" ] ''
      run bash ${../lib/skein-seed.sh} seed_skein_logo "$HOME/.local/share/skein" ${../common/.config/fastfetch/ascii.txt}
    '';
    # After Skein's copy of kitty.conf, which the font is written into. The PATH holds what skein-font-set calls.
    home.activation.dotfilesSkeinSettings = lib.hm.dag.entryAfter [ "linkGeneration" "skeinKittyConfig" ] ''
      run env PATH="${lib.makeBinPath (with pkgs; [ bash coreutils fontconfig gnugrep gnused libnotify procps ])}:$PATH" \
        bash ${../lib/skein-seed.sh} seed_skein_settings "$HOME/.local/share/skein"
    '';
  };
}
