#!/usr/bin/env bash
# What bootstrap.sh saves before a switch on the Mac, and how it is put back. Sourced by lib/mac-bootstrap.sh.
#
#   ~/.local/state/dotfiles/previous-system   link to the system that ran before; keeps it from Nix's cleanup
#   ~/.local/state/dotfiles/go-back.txt       the commands to return to it
#   ~/.local/state/dotfiles/macos-settings.sh the commands that put macOS's settings back as they were before Nix
#   ~/.local/state/dotfiles/backups/<date>/   home/ and system/ with the files, in-the-way (a list), restore.txt
#
# The files can hold private data, so only the user can open the folder, and nothing prints their content.
# To stay small: no backup when nothing changed since the last one, and only the newest MAC_KEEP_BACKUPS that
# hold nothing but copies. A backup with files that were moved out of the way may be the only one there is, so
# it is never deleted.

MAC_STATE="$HOME/.local/state/dotfiles"
MAC_KEEP_BACKUPS=5
mac_backup_dir=""

# The user's own files that a switch edits in place (nix/dotfiles.nix).
mac_edited_files() {
  local file
  for file in "$HOME/.claude/settings.json" "$HOME/.ssh/config"; do
    [[ ! -f $file ]] || printf '%s\n' "$file"
  done
}

# Where file $1 goes inside a backup.
mac_backup_path() {
  case "$1" in
    "$HOME"/*) printf 'home/%s\n' "${1#"$HOME"/}" ;;
    *) printf 'system/%s\n' "${1#/}" ;;
  esac
}

# The finished backups, oldest first.
mac_backups() {
  [[ -d $MAC_STATE/backups ]] || return 0
  find "$MAC_STATE/backups" -mindepth 1 -maxdepth 1 -type d -name '[0-9]*' -not -name '*.partial' | sort
}

mac_same_file() {
  if [[ -L $1 && -L $2 ]]; then
    [[ "$(readlink "$1")" == "$(readlink "$2")" ]]
  else
    diff -rq "$1" "$2" >/dev/null 2>&1
  fi
}

# Whether the newest backup already holds the edited files as they are now. One that lists files in the way is not
# used again, because the next switch would then move those files too.
mac_backup_is_current() {
  local newest file
  newest="$(mac_backups | tail -1)"
  [[ -n $newest && ! -s $newest/in-the-way ]] || return 1
  while IFS= read -r file; do
    [[ -z $file ]] || cmp -s "$file" "$newest/$(mac_backup_path "$file")" || return 1
  done < <(mac_edited_files)
  mac_backup_dir="$newest"
}

# Copies file $1 into the unfinished backup $2 and compares the two. $3: -P keeps a link a link, -L copies what
# it points to.
mac_copy_file() {
  local copy
  copy="$2/$(mac_backup_path "$1")"
  if ! mkdir -p "$(dirname "$copy")" || ! cp -Rp "$3" "$1" "$copy" || ! mac_same_file "$1" "$copy"; then
    echo "Could not save a copy of $1." >&2
    return 1
  fi
}

mac_restore_text() {
  local file list
  if [[ -s $1/in-the-way ]]; then
    echo "These files were moved out of the way. Go back to the previous system first (see ../../go-back.txt),"
    echo "so that Nix's links are gone. -n leaves a file alone that is there again."
    while IFS= read -r file; do
      case "$file" in
        "$HOME"/*) printf '  cp -Rpn %q %q\n' "$2/$(mac_backup_path "$file")" "$file" ;;
        *) printf '  sudo mv -n %q %q\n' "$file.before-nix-darwin" "$file" ;;
      esac
    done <"$1/in-the-way"
  fi
  list="$(mac_edited_files)"
  if [[ -n $list ]]; then
    echo "A switch may have edited these. Copy one back only if it went wrong, because it also undoes your later changes."
    while IFS= read -r file; do
      printf '  cp -p %q %q\n' "$2/$(mac_backup_path "$file")" "$file"
    done <<<"$list"
  fi
}

# Saves the files in the way ($1, one per line) and the ones a switch edits. Moves nothing. Sets mac_backup_dir,
# which stays empty when there was nothing to save.
mac_save_files() {
  local conflicts="$1" file name partial
  mac_backup_dir=""
  if [[ -z $conflicts ]]; then
    [[ -n "$(mac_edited_files)" ]] || return 0
    if mac_backup_is_current; then return 0; fi
  fi

  mkdir -p "$MAC_STATE/backups" && chmod 700 "$MAC_STATE/backups" || return 1
  while name="$MAC_STATE/backups/$(date +%Y-%m-%d-%H%M%S)"; [[ -e $name ]]; do sleep 1; done
  partial="$(mktemp -d "$name.XXXXXX")" || return 1
  mv "$partial" "$name.partial" || return 1
  partial="$name.partial"

  if ! {
    while IFS= read -r file; do
      [[ -z $file ]] || mac_copy_file "$file" "$partial" -P || return 1
    done <<<"$conflicts"
    while IFS= read -r file; do
      [[ -z $file ]] || mac_copy_file "$file" "$partial" -L || return 1
    done < <(mac_edited_files)
  }; then return 1; fi
  if [[ -n $conflicts ]]; then printf '%s\n' "$conflicts" >"$partial/in-the-way" || return 1; fi
  mac_restore_text "$partial" "$name" >"$partial/restore.txt" || return 1
  mv "$partial" "$name" || return 1
  mac_backup_dir="$name"
}

# The macOS settings that a switch to system $1 writes, one per line: domain, key and value, with tabs between them.
mac_settings() {
  [[ -n $1 ]] || return 0
  # shellcheck disable=SC2016 # the dollar signs are Perl's
  /usr/bin/perl -0777 -ne '
    while (/defaults write (\S+) (\S+) (?:-dict-add (\S+) )?\x27(<\?xml.*?<\/plist>)/gs) {
      my ($domain, $key, $entry, $value) = ($1, $2, $3, $4);
      $value =~ s/.*<plist[^>]*>\s*//s;
      $value =~ s/<(true|false)\/>/$1/g;
      $value =~ s/<key>(.*?)<\/key>\s*/$1=/gs;
      $value =~ s/<[^>]*>//g;
      $value =~ s/\s+/ /g;
      $value =~ s/^ | $//g;
      print join("\t", $domain, $key, (defined $entry ? "$entry: " : "") . $value), "\n";
    }
    if (my ($apps) = /dock_set_apps "\$@"\x27 dock (.*)/) { # lib/dock.sh
      print "com.apple.dock\tpersistent-apps\t", join(", ", $apps =~ /([^\/]+)\.app/g), "\n";
    }' "$1/activate"
}

# Going back to an older system leaves macOS's settings as they are. So this writes the commands that put back
# what a switch to system $1 replaces, or that delete a setting that was not there. Each setting is saved only
# once: later its value is the one from Nix.
mac_save_settings() {
  local file="$MAC_STATE/macos-settings.sh" domain key all old
  [[ -n "$(mac_settings "$1")" ]] || return 0
  mkdir -p "$MAC_STATE" || return 1
  rm -f "$file.partial"
  (
    umask 077
    if [[ -f $file ]]; then cat "$file"; else echo "# macOS's settings from before Nix. Log out and in after running this."; fi >"$file.partial"
  ) || return 1
  while IFS=$'\t' read -r domain key; do
    ! grep -Eq "^defaults (write|delete) $domain $key( |\$)" "$file.partial" || continue
    all="$(defaults export "$domain" -)" || return 1
    if old="$(printf '%s\n' "$all" | plutil -extract "${key//./\\.}" xml1 -o - - 2>/dev/null)"; then
      printf 'defaults write %s %s %q\n' "$domain" "$key" "$old"
    else
      printf 'defaults delete %s %s\n' "$domain" "$key"
    fi >>"$file.partial" || return 1
  done < <(mac_settings "$1" | cut -f 1,2 | sort -u)
  mv "$file.partial" "$file"
}

# Links the running system ($1, empty on a new Mac) so that Nix keeps it, and writes down the way back.
mac_save_system() {
  mkdir -p "$MAC_STATE" || return 1
  if [[ -n $1 ]]; then
    mac_run_nix build --out-link "$MAC_STATE/previous-system" "$1" || return 1
  fi
  {
    echo "To go back to the system from before the switch of $(date '+%Y-%m-%d %H:%M'):"
    if [[ -n $1 ]]; then
      echo "  sudo nix-env -p $MAC_PROFILE --set $1 && sudo $1/activate"
      echo "Homebrew apps are not installed or removed by that."
    else
      echo "  sudo darwin-uninstaller"
      echo "and, to remove Nix as well:"
      echo "  sudo $MAC_NIX_DIR/nix-installer uninstall"
      echo "The apps from Homebrew stay."
    fi
    if [[ "$(mac_homebrew)" != own ]]; then
      echo "Homebrew itself then still comes from Nix, and stops working when Nix is removed or cleaned up. For one without Nix:"
      mac_unpin_homebrew
    fi
    if [[ -f $MAC_STATE/macos-settings.sh ]]; then
      echo "macOS's settings (Dock, Finder, keyboard) stay as Nix set them. For the ones from before Nix, afterwards:"
      echo "  bash $MAC_STATE/macos-settings.sh"
    fi
    [[ -z $mac_backup_dir ]] || echo "Your own files from before it: $mac_backup_dir/restore.txt"
  } >"$MAC_STATE/go-back.txt"
}

# Moves the files that the backup lists out of the way, right before a switch. Yours go into the backup, in
# place of their copies; the ones in /etc get the name nix-darwin uses. Stops at the first problem.
mac_move_aside() {
  local file saved
  [[ -n $mac_backup_dir && -s $mac_backup_dir/in-the-way ]] || return 0
  while IFS= read -r file <&3; do
    [[ -e $file || -L $file ]] || continue # moved by an earlier run
    case "$file" in
      "$HOME"/*)
        saved="$mac_backup_dir/$(mac_backup_path "$file")"
        mv "$saved" "$saved.copy" && mv "$file" "$saved" || return 1
        rm -rf "$saved.copy"
        ;;
      *)
        if [[ -e $file.before-nix-darwin ]]; then
          echo "$file.before-nix-darwin exists already, so $file was left where it is." >&2
          return 1
        fi
        sudo mv "$file" "$file.before-nix-darwin" || return 1
        ;;
    esac
  done 3<"$mac_backup_dir/in-the-way"
}

# Copies file $1 back from the backup. Beside its place first, so that an interrupted copy never looks like the file.
mac_return_file() {
  rm -rf "${1:?}.putting-back"
  cp -RpP "$mac_backup_dir/$(mac_backup_path "$1")" "$1.putting-back" && mv "$1.putting-back" "$1"
}

# Puts them back, after a switch that failed. Replaces only a link; a file that is there again is left alone.
mac_put_back() {
  local file failed=0
  [[ -n $mac_backup_dir && -s $mac_backup_dir/in-the-way ]] || return 0
  while IFS= read -r file <&3; do
    case "$file" in
      "$HOME"/*)
        if [[ -L $file && "$(readlink "$file")" == /nix/store/*-home-manager-files/* ]]; then rm "$file"; fi
        [[ -e $file || -L $file ]] || mac_return_file "$file" || failed=1
        ;;
      *)
        [[ -e $file.before-nix-darwin ]] || continue
        if [[ -L $file && "$(readlink "$file")" == /etc/static/* ]]; then sudo rm "$file"; fi
        [[ -e $file || -L $file ]] || sudo mv "$file.before-nix-darwin" "$file" || failed=1
        ;;
    esac
  done 3<"$mac_backup_dir/in-the-way"
  return "$failed"
}

# Deletes unfinished backups, and the oldest that only hold copies of files which are still in place.
mac_prune_backups() {
  local dir copies extra
  [[ -d $MAC_STATE/backups ]] || return 0
  find "$MAC_STATE/backups" -mindepth 1 -maxdepth 1 -type d -name '[0-9]*.partial' -exec rm -rf {} +
  copies="$(mac_backups | while IFS= read -r dir; do [[ -e $dir/in-the-way ]] || printf '%s\n' "$dir"; done)"
  [[ -n $copies ]] || return 0
  extra=$(($(printf '%s\n' "$copies" | wc -l) - MAC_KEEP_BACKUPS))
  (( extra > 0 )) || return 0
  printf '%s\n' "$copies" | head -n "$extra" | while IFS= read -r dir; do
    [[ $dir == "$MAC_STATE/backups/"[0-9]* ]] && rm -rf "$dir"
  done
}

# Everything before a switch, except moving files. $1: the files in the way, $2: the running system, $3: the new one.
mac_backup() {
  mac_save_files "$1" && mac_save_settings "${3:-}" && mac_save_system "$2" && mac_prune_backups
}

# For the dry run: what mac_backup would save. $1: the files in the way.
mac_show_backup() {
  local edited count
  mac_title "Backup before the switch"
  edited="$(mac_edited_files)"
  if [[ -n $1 ]]; then
    mac_info "saved, then moved out of the way:"
    printf '%s\n' "$1" | mac_list
  fi
  if [[ -n $edited ]]; then
    if [[ -z $1 ]] && mac_backup_is_current; then
      mac_info "the files a switch edits are the same as in the last backup, so there is no new one"
    else
      mac_info "saved, because a switch can edit them:"
      printf '%s\n' "$edited" | mac_list
    fi
  fi
  [[ -n $1$edited ]] || mac_info "no files to save"
  count="$(mac_backups | wc -l | tr -d ' ')"
  if (( count > 0 )); then
    mac_info "$count backup(s) in $MAC_STATE/backups, $(du -sh "$MAC_STATE/backups" | awk '{ print $1 }')"
  else
    mac_info "folder: $MAC_STATE/backups"
  fi
}
