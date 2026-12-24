#!/usr/bin/env bash
# The part of the Mac setup that changes the running system. Sourced by lib/mac-bootstrap.sh, which calls
# mac_switch after a preview without problems, and never with --check or --dry-run.
#
# A switch is two actions: the profile gets a new generation, then that system's own script changes the Mac
# step by step. The second one can stop halfway, so a failure offers the way back.
# shellcheck disable=SC2154 # mac_nix and mac_new are set in lib/mac-bootstrap.sh

mac_has_terminal() { [[ -t 0 ]]; }

# Runs system $1: the same two commands as darwin-rebuild, but for the exact system that was reviewed.
# darwin-rebuild would build again, from files that may have changed since the preview.
mac_activate() {
  sudo -H "$(dirname "$mac_nix")/nix-env" -p "$MAC_PROFILE" --set "$1" && sudo -H "$1/activate"
}

mac_loaded() {
  case "$1" in
    *" (system)") launchctl print "system/${1% (*}" ;;
    *) launchctl print "gui/$(id -u)/${1% (*}" ;;
  esac >/dev/null 2>&1
}

# Tries for some seconds, because a switch can restart the daemon.
mac_daemon_answers() {
  local try
  for try in 1 2 3 4 5; do
    if mac_run_nix store ping >/dev/null 2>&1; then return 0; fi
    (( try == 5 )) || sleep 2
  done
  return 1
}

# Links that Home Manager should have made and that are missing or lead nowhere.
mac_missing_links() {
  local files file
  files="$(mac_part "$mac_new" home-manager-files)" && [[ -n $files ]] || return 0
  while IFS= read -r file; do
    [[ -e $HOME/${file#./} ]] || printf '%s\n' "$HOME/${file#./}"
  done < <(cd "$files/" && find . \( -type l -o -type f \) -not -name .keep | sort)
}

# Compares the Mac with the system it was switched to. Only reports.
mac_verify() {
  local missing service
  mac_title "Checking the new system"
  if [[ "$(readlink "$MAC_RUNNING")" == "$mac_new" && "$(mac_profile_system)" == "$mac_new" ]]; then
    mac_ok "it is the one running, and the profile's newest generation"
  else
    mac_block "the running system is not the one that was built: $mac_new"
  fi

  if mac_daemon_answers; then
    mac_ok "the Nix daemon answers"
  else
    mac_block "the Nix daemon does not answer. Restart the Mac and run this again"
  fi

  missing="$(mac_missing_links; mac_home_conflicts)"
  if [[ -z $missing ]]; then
    mac_ok "the dotfiles are linked"
  else
    mac_block "these files are not linked, or lead nowhere:"
    printf '%s\n' "$missing" | mac_list
  fi

  missing="$(mac_services "$mac_new" | while IFS= read -r service; do mac_loaded "$service" || printf '%s\n' "$service"; done)"
  if [[ -z $missing ]]; then
    mac_ok "the background services are loaded"
  else
    mac_warn "these background services are not loaded; logging out and in again may start them:"
    printf '%s\n' "$missing" | mac_list
  fi

  missing="$(mac_casks "$mac_new")"
  if [[ -z $missing ]]; then
    : # none declared
  elif [[ ! -x $MAC_BREW ]]; then
    mac_warn "Homebrew is missing, although the switch installs it, so these apps were skipped. The reason is in the output above:"
    printf '%s\n' "$missing" | mac_list
  else
    missing="$(mac_missing_casks "$missing")"
    if [[ -z $missing ]]; then
      mac_ok "the Homebrew apps are installed"
    else
      mac_warn "these Homebrew apps are not installed. The reason is in the output above; run this again to retry them:"
      printf '%s\n' "$missing" | mac_list
    fi
  fi
}

# After a switch that failed. $1: the system from before, empty on a new Mac.
mac_recover() {
  local answer="" result=1
  mac_title "The switch did not finish"
  mac_info "The reason is in the output above. This Mac may now be a mix of the old and the new system."
  if [[ -n $1 ]]; then
    read -r -p "Go back to the previous system now? [Y/n] " answer || true
    case "$answer" in
      n | N | no) mac_return_files || true ;;
      *)
        result=0
        mac_go_back "$1" || result=$?
        if (( result == 1 )); then mac_info "going back failed too"; fi
        ;;
    esac
  else
    mac_return_files || true
  fi
  if (( result != 1 )); then
    MAC_DONE="${MAC_DONE:+$MAC_DONE, }the switch failed and the previous system is active again"
    mac_block "the switch failed. The previous system is active again; Homebrew apps installed meanwhile stay"
  else
    MAC_DONE="${MAC_DONE:+$MAC_DONE, }a switch was started and did not finish"
    mac_block "the switch did not finish. Fix the reason and run this again: it continues from here. To go back by hand: $MAC_STATE/go-back.txt"
  fi
}

mac_after_switch() {
  mac_title "From now on"
  mac_info "open a new terminal, so that it finds the new commands"
  mac_info "change something: edit nix/, look at ./bootstrap.sh --dry-run, then run ./bootstrap.sh"
  mac_info "a new file needs git add first. Editing a linked dotfile needs no switch"
  mac_info "update: upd"
  mac_info "go back: $MAC_STATE/go-back.txt has the commands"
}

# Asks, then backs up, switches and checks. $1: the system to go back to, empty on a new Mac; $2: files in the way.
mac_switch() {
  local answer="" worked="" conflicts="$2" again="" missing
  mac_title "Switch"
  if ! mac_has_terminal; then
    mac_info "not offered, because there is no terminal to ask in"
    return 0
  fi
  mac_info "This changes the running Mac as shown above, and needs your password. Homebrew may ask for it again."
  missing="$(mac_casks "$mac_new")"
  if [[ -n $missing && -x $MAC_BREW ]]; then missing="$(mac_missing_casks "$missing")"; fi
  if [[ -n $missing ]]; then
    mac_info "Homebrew downloads all missing apps before it installs the first one. With many apps it shows nothing new"
    mac_info "for many minutes. That is normal: leave it running."
  fi
  [[ -z $2 ]] || mac_info "The files in the way are saved and moved aside first."
  read -r -p "Switch to this system now? [y/N] " answer || true
  case "$answer" in
    y | Y | yes) ;;
    *) printf '\n'; mac_info "not switched"; return 0 ;;
  esac

  if ! sudo -v; then
    mac_block "no administrator rights, so nothing was switched"
    return 0
  fi
  # An interrupted switch starts over: its files go back first, so that one backup has them all again.
  if mac_read_note; then
    again=yes
    mac_backup_dir="$mac_note_backup"
    if ! mac_put_back; then
      mac_block "not every file from the interrupted switch could be put back; they are in $mac_backup_dir. Nothing was switched"
      return 0
    fi
    conflicts="$(mac_etc_conflicts; mac_home_conflicts)"
  fi
  if ! mac_backup "$conflicts" "$1" "$mac_new"; then
    mac_block "the backup failed, so nothing was moved or switched"
    return 0
  fi
  mac_ok "backup in $MAC_STATE"

  if ! mac_write_note "$1" "$mac_new"; then
    mac_block "could not write in $MAC_STATE, so nothing was moved or switched"
    return 0
  fi
  trap : INT # Ctrl-C stops the command that is running, and this script goes on with the way back
  if ! mac_move_aside; then
    trap - INT
    if mac_put_back; then
      [[ -n $again ]] || mac_remove_note
      mac_block "a file could not be moved out of the way. The others are back, and nothing was switched"
    else
      mac_block "a file could not be moved out of the way, and not all are back; they are in $mac_backup_dir. Nothing was switched"
    fi
    return 0
  fi
  if mac_activate "$mac_new"; then worked=yes; fi
  trap - INT

  if [[ -z $worked ]]; then
    mac_recover "$1"
    return 0
  fi
  mac_remove_note
  MAC_DONE="${MAC_DONE:+$MAC_DONE, }this Mac was switched to the new system"
  mac_find_nix || true # the switch can replace the Nix that was used so far
  mac_verify
  mac_after_switch
  if [[ "$(mac_settings "$1")" != "$(mac_settings "$mac_new")" ]]; then
    mac_info "log out and in once: some of macOS's settings changed, and not all of them show before that"
  fi
}
