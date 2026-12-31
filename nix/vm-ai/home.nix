{ ai, root }:
{ config, lib, pkgs, checkout, osConfig, ... }:
let
  systemctl = "${pkgs.systemd}/bin/systemctl";
  readlink = "${pkgs.coreutils}/bin/readlink";
  barDropIn = "$HOME/.config/systemd/user/skein-bar.service.d/skeinos.conf";
  # Ask the running bar with its own Quickshell, which a newer client may not understand.
  askLocked = ''
    pid=$(${systemctl} --user show skein-bar.service -p MainPID --value || true)
    locked=
    if [[ ''${pid:-0} != 0 ]]; then locked=$(/proc/$pid/exe -c skein ipc call lock isLocked || true); fi
  '';
  # The lock screen is part of the bar, so only an exact "false" allows a restart.
  restartAfterUnlock = ''
    while ${pkgs.coreutils}/bin/sleep 2; ${systemctl} --user is-active --quiet skein-bar.service; do
      ${askLocked}
      if [[ $locked == false ]]; then
        exec ${systemctl} --user try-restart skein-bar.service
      fi
    done
  '';
  inherit (import ../links.nix { inherit config lib checkout; }) link;
  skillLinks = lib.concatMap (dir: map (name: {
    name = "${dir}/${name}";
    value.source = "${root}/default/agents/skills/${name}";
  }) [ "skein" "diagnose-crash" ]) [
    ".agents/skills" ".claude/skills" ".codex/skills" ".pi/agent/skills" ".gemini/config/skills"
  ];
  # brain and sync need the `brain` command and the notes vault, which SkeinOS does not have.
  sharedSkills = removeAttrs (lib.filterAttrs (_: type: type == "directory")
    (builtins.readDir ../../common/.agents/skills)) [ "brain" "sync" ];
  # One link per folder: Codex skips a linked SKILL.md.
  sharedLinks = lib.concatMap (dir: map (name: {
    name = "${dir}/${name}";
    value.source = link "common/.agents/skills/${name}";
  }) (builtins.attrNames sharedSkills)) [ ".agents/skills" ".claude/skills" ];
in
{
  home.file = lib.mkIf ai ({
    ".agents/AGENTS.md".source = link "common/.agents/AGENTS.md";
    # Codex reads only its own AGENTS.md.
    ".codex/AGENTS.md".source = link "common/.agents/AGENTS.md";
    ".claude/CLAUDE.md".source = link "common/.claude/CLAUDE.md";
    ".claude/agents/worker.md".source = link "common/.claude/agents/worker.md";
  } // builtins.listToAttrs (skillLinks ++ sharedLinks));

  # Capture the previous setting before Home Manager replaces the runtime.
  home.activation.skeinBeforeAI = lib.hm.dag.entryBetween [ "linkGeneration" ] [ "writeBoundary" ] ''
    previousAI=off
    old="$HOME/.local/share/skein/libexec"
    if [[ -d "$old/agents" ]]; then
      previousAI=on
    fi
    previousBar=$(${readlink} -f "${barDropIn}" 2>/dev/null || true)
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
    # The bar's drop-in names Skein and Quickshell, so it changes with either, and with AI on or off.
    if [[ $previousBar != "$(${readlink} -f "${barDropIn}")" ]] &&
       ${systemctl} --user is-active --quiet skein-session.target; then
      run ${systemctl} --user daemon-reload
      # Home Manager already stops removed units during reloadSystemd.
      ${lib.optionalString ai "if [[ $previousAI != on ]]; then run ${systemctl} --user start skein-crash-watch.service; fi"}
      # Never tear down the lock screen. A locked session restarts the bar after the unlock.
      ${askLocked}
      case $locked in
        false) run ${systemctl} --user restart skein-bar.service ;;
        true)
          if ! ${systemctl} --user is-active --quiet skein-bar-after-unlock.service; then
            run ${pkgs.systemd}/bin/systemd-run --user --collect --quiet --expand-environment=no \
              --unit=skein-bar-after-unlock ${pkgs.bash}/bin/bash -c ${lib.escapeShellArg restartAfterUnlock}
          fi ;;
      esac
      if [[ $previousAI != ${if ai then "on" else "off"} ]]; then run ${osConfig.programs.hyprland.package}/bin/hyprctl -i 0 reload || true; fi
    fi
  '';
}
