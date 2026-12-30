{ ai, root }:
{ config, lib, pkgs, checkout, osConfig, ... }:
let
  systemctl = "${pkgs.systemd}/bin/systemctl";
  inherit (import ../links.nix { inherit config lib checkout; }) link;
  skillLinks = lib.concatMap (dir: map (name: {
    name = "${dir}/${name}";
    value.source = "${root}/default/agents/skills/${name}";
  }) [ "skein" "diagnose-crash" ]) [
    ".agents/skills" ".claude/skills" ".codex/skills" ".pi/agent/skills" ".gemini/config/skills"
  ];
in
{
  home.file = lib.mkIf ai ({
    ".agents/AGENTS.md".source = link "common/.agents/AGENTS.md";
    ".claude/CLAUDE.md".source = link "common/.claude/CLAUDE.md";
  } // builtins.listToAttrs skillLinks);

  # Capture the previous setting before Home Manager replaces the runtime.
  home.activation.skeinBeforeAI = lib.hm.dag.entryBetween [ "linkGeneration" ] [ "writeBoundary" ] ''
    previousAI=off
    old="$HOME/.local/share/skein/libexec"
    if [[ -d "$old/agents" ]]; then
      previousAI=on
    fi
    ${lib.optionalString (!ai) ''
      if [[ -x "$old/agents/skein-agents-setup" ]] &&
         [[ $("${pkgs.jq}/bin/jq" -r '.statusLine.command // empty' "$HOME/.claude/settings.json" 2>/dev/null) == */agents/skein-claude-statusline ]]; then
        run mkdir -p "$HOME/.local/state/skein/toggles"
        run touch "$HOME/.local/state/skein/toggles/ai-claude-limits"
        run env PATH="${pkgs.jq}/bin:$PATH" "$old/agents/skein-agents-setup" claude --remove
      fi
    ''}
  '';

  home.activation.skeinAfterAI = lib.hm.dag.entryAfter [ "reloadSystemd" "linkGeneration" ] ''
    ${lib.optionalString ai ''
      if [[ -f "$HOME/.local/state/skein/toggles/ai-claude-limits" ]]; then
        run env PATH="${pkgs.jq}/bin:$PATH" ${root}/libexec/agents/skein-agents-setup claude
        run rm -f "$HOME/.local/state/skein/toggles/ai-claude-limits"
      fi
    ''}
    if [[ $previousAI != ${if ai then "on" else "off"} ]] &&
       ${systemctl} --user is-active --quiet skein-session.target; then
      run ${systemctl} --user daemon-reload
      # Home Manager already stops removed units during reloadSystemd.
      ${lib.optionalString ai "run ${systemctl} --user start skein-crash-watch.service"}
      # Never tear down the lock screen. Defer a locked session to next login.
      if [[ $(${pkgs.quickshell}/bin/qs -c skein ipc call lock isLocked) == false ]]; then
        run ${systemctl} --user restart skein-bar.service
      fi
      run ${osConfig.programs.hyprland.package}/bin/hyprctl -i 0 reload || true
    fi
  '';
}
