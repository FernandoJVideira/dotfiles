#!/usr/bin/env bash
# What lets bootstrap.sh continue after it was stopped halfway on the Mac. Sourced by lib/mac-bootstrap.sh.
#
# Most steps simply start again, because they leave nothing half done. A switch can: it moves files aside, then
# changes the Mac step by step. So it writes a note first, and removes it when it is finished or undone. A note
# that is still there on the next run means that the switch was interrupted, or failed and was left that way.
#
#   ~/.local/state/dotfiles/switch-started   four lines: when, the system before, the new one, the backup
#   ~/.local/state/dotfiles/lock             held while a run can change something
# shellcheck disable=SC2154 # the mac_ and MAC_ variables that are not set here are set in the other lib/mac-*.sh

mac_note_when="" # empty: no unfinished switch
mac_note_old=""  # empty on a new Mac
mac_note_new=""
mac_note_backup=""

mac_left=""      # what is still to do, for a run that is stopped
mac_downloads="" # the temporary folder with Lix, while it is installed

# $1: the system before the switch, $2: the new one.
mac_write_note() {
  local note="$MAC_STATE/switch-started"
  printf '%s\n' "$(date '+%Y-%m-%d %H:%M')" "$1" "$2" "$mac_backup_dir" >"$note.new" && mv "$note.new" "$note" || return 1
  sync # so that it survives a power cut, like the files that move next
}

mac_remove_note() { rm -f "$MAC_STATE/switch-started"; }

mac_profile_system() { (cd "$MAC_PROFILE" 2>/dev/null && pwd -P) || true; }

# Reads the note; 1 when no switch is unfinished. When a system that is not in the note is running, and it is the
# profile's newest, a later darwin-rebuild has finished, and the note is out of date.
mac_read_note() {
  local running
  mac_note_when="" mac_note_old="" mac_note_new="" mac_note_backup=""
  [[ -s $MAC_STATE/switch-started ]] || return 1
  {
    IFS= read -r mac_note_when
    IFS= read -r mac_note_old
    IFS= read -r mac_note_new
    IFS= read -r mac_note_backup
  } <"$MAC_STATE/switch-started" || true
  running="$(readlink "$MAC_RUNNING" || true)"
  if [[ -n $running && $running != "$mac_note_old" && $running != "$mac_note_new" && $running == "$(mac_profile_system)" ]]; then
    mac_note_when="" mac_note_old="" mac_note_new="" mac_note_backup=""
    return 1
  fi
}

# Whether no switch is unfinished and the running system is the profile's newest.
mac_is_settled() {
  if mac_read_note; then return 1; fi
  [[ "$(readlink "$MAC_RUNNING")" == "$(mac_profile_system)" ]]
}

# Puts back the files that were moved aside, and says where they are.
mac_return_files() {
  if ! mac_put_back; then
    mac_info "not every file could be put back; they are in $mac_backup_dir"
    return 1
  fi
  [[ -n $mac_backup_dir && -s $mac_backup_dir/in-the-way ]] || return 0
  mac_info "the files that were moved out of the way are back, except where another file is now. All are in $mac_backup_dir too"
}

# Activates system $1 and then returns the files; in this order, because the old system
# removes the links of the new one first. Returns 1 when the system could not be activated, 2 when only some files
# are not back.
mac_go_back() {
  local result=0
  mac_activate "$1" || result=1
  mac_return_files || (( result > 0 )) || result=2
  (( result > 0 )) || mac_remove_note
  return "$result"
}

# Asks what to do about the switch in the note. Returns 0 to go on to the preview, which leads to the switch again,
# and 1 to stop here.
mac_resume() {
  local answer="" result=0
  mac_title "The switch of $mac_note_when did not finish"
  mac_info "This Mac may be a mix of two systems."
  if [[ -n $mac_note_backup && -s $mac_note_backup/in-the-way ]]; then
    mac_info "Your files that were moved out of the way are in $mac_note_backup"
  fi
  if [[ -z $mac_note_old || ! -x $mac_note_old/activate ]]; then
    mac_info "It continues below: you see the preview again, and are asked before anything changes."
    return 0
  fi
  if mac_has_terminal; then
    mac_info "f      finish it: shows the preview again and asks before it switches"
    mac_info "b      go back to the system from before it and return your files (needs your password)"
    mac_info "Enter  leave everything as it is"
    read -r -p "Finish it or go back? [f/b/Enter] " answer || true
  fi
  case "$answer" in
    f | F | finish) return 0 ;;
    b | B | back) ;;
    *)
      printf '\n'
      mac_block "the switch is still unfinished. Run this again in a terminal to finish it or go back"
      return 1
      ;;
  esac

  mac_backup_dir="$mac_note_backup"
  mac_go_back "$mac_note_old" || result=$?
  case "$result" in
    0) mac_ok "the system from before the switch is active again" ;;
    1) mac_block "going back did not work. The reason is in the output above; run this again to retry" ;;
    2) mac_block "the system from before the switch is active again, but some of your files are not back" ;;
  esac
  if (( result != 1 )); then MAC_DONE="${MAC_DONE:+$MAC_DONE, }the unfinished switch was undone"; fi
  return 1
}

# Two runs would move each other's files. The system lets go of the lock when this script ends, however it ends.
mac_lock() {
  local result=0
  if ! mkdir -p "$MAC_STATE" || ! : >>"$MAC_STATE/lock"; then
    echo "Cannot write in $MAC_STATE." >&2
    return 1
  fi
  exec 9>>"$MAC_STATE/lock"
  lockf -s -t 0 9 || result=$?
  if (( result == 75 )); then
    echo "Another bootstrap.sh is running. Wait until it has finished, or stop it, then run this again." >&2
    return 1
  fi
}

mac_remove_downloads() {
  [[ -n $mac_downloads && -d $mac_downloads ]] || return 0
  rm -f "${mac_downloads:?}/lix-installer" "${mac_downloads:?}/lix-$MAC_LIX_VERSION-aarch64-darwin.tar.xz"
  rmdir "$mac_downloads" || true
  mac_downloads=""
}

# Runs when the script ends before its summary: Ctrl-C, a closed terminal, or an error nobody expected.
mac_stopped() {
  # stopped while a token was typed: show again what is typed
  { stty echo </dev/tty; } 2>/dev/null || true
  mac_remove_downloads
  printf '\n\nStopped before the end.\n'
  printf '  done:      %s\n' "${MAC_DONE:-nothing was changed}"
  [[ -z $mac_left ]] || printf '  not done:  %s\n' "$mac_left"
  [[ ! -s $MAC_STATE/switch-started ]] || printf '  A switch is unfinished. The next run offers to finish it or go back.\n'
  printf 'Run ./bootstrap.sh again to continue; what is done is not done twice.\n'
}
