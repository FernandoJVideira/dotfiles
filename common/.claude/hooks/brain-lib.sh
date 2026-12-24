#!/usr/bin/env bash
# Shared by the brain hooks. The Brain is an Obsidian-style vault (default ~/Brain, BRAIN_DIR overrides)
# with one folder per project: projects/<id>/ (active, dormant) or archive/projects/<id>/, each with
# project.yml and brief.md.

BRAIN_DIR="${BRAIN_DIR:-$HOME/Brain}"

# The hook's JSON arrives on stdin; read it once into $HOOK_INPUT and pull fields from it.
brain_read_input() {
  HOOK_INPUT="$(cat 2>/dev/null || true)"
}

brain_field() {
  printf '%s' "$HOOK_INPUT" | jq -r --arg k "$1" '.[$k] // empty' 2>/dev/null
}

# `key: value` from a project.yml (flat keys only)
brain_yml() {
  awk -v k="$2" 'index($0, k ": ") == 1 { sub("^" k ": +", ""); sub(/[ \r]+$/, ""); print; exit }' "$1" 2>/dev/null
}

# host/owner/repo, lowercase, from an origin URL: scp-like, ssh:// with user and port, https with credentials
_brain_norm_remote() {
  local r="$1"
  r="$(printf '%s' "$r" | tr '[:upper:]' '[:lower:]' | sed -E 's#/+$##; s#\.git$##')"
  if [[ $r == *://* ]]; then
    printf '%s' "$r" | sed -E 's#^[^:/]+://##; s#^[^/]*@##; s#^([^/:]+):[0-9]+/#\1/#'
  else
    printf '%s' "$r" | sed -E 's#^[^/]*@##; s#^([^/:]+):#\1/#'
  fi
}

# brain_resolve <dir>: find the project folder from project.yml files in projects/ and archive/projects/.
# Prints the folder (one match; exit 0), nothing (unknown; exit 1) or every candidate, one per line (ambiguous; exit 2).
# With an origin remote only `remotes` are compared. Without one, the lowercased name of the git top level (or of
# the folder) is compared with `aliases`; `id` never matches, and neither does $HOME.
brain_resolve() {
  local dir="$1" remote top name f hits=() out
  [[ $dir -ef $HOME ]] && return 1
  remote="$(git -C "$dir" remote get-url origin 2>/dev/null || true)"
  if [[ -n $remote ]]; then
    remote="$(_brain_norm_remote "$remote")"
    name=""
  else
    top="$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null || true)"
    top="${top:-$dir}"
    [[ $top -ef $HOME ]] && return 1
    name="$(basename "$top" | tr '[:upper:]' '[:lower:]')"
  fi
  [[ -n $remote || -n $name ]] || return 1
  out="$(awk -v rem="$remote" -v ali="$name" '
    FNR == 1 { sec = ""; hit = 0 }
    /^[A-Za-z_]+:/ { sec = ($0 ~ /^remotes:/) ? "r" : ($0 ~ /^aliases:/) ? "a" : ""; next }
    sec != "" && /^[ \t]*-[ \t]/ {
      v = $0; sub(/^[ \t]*-[ \t]+/, "", v); sub(/[ \t\r]+$/, "", v); v = tolower(v)
      if (!hit && ((sec == "r" && rem != "" && v == rem) || (sec == "a" && ali != "" && v == ali))) { print FILENAME; hit = 1 }
    }' "$BRAIN_DIR"/projects/*/project.yml "$BRAIN_DIR"/archive/projects/*/project.yml 2>/dev/null)"
  [[ -n $out ]] || return 1
  while IFS= read -r f; do hits+=("${f%/project.yml}"); done <<<"$out"
  printf '%s\n' "${hits[@]}"
  [[ ${#hits[@]} -eq 1 ]] || return 2
}

# `key: value` from the frontmatter (the first --- block) of a note
brain_front() {
  awk -v k="$2" '
    NR == 1 && $0 != "---" { exit }
    NR > 1 && $0 == "---" { exit }
    NR > 1 && index($0, k ": ") == 1 { sub("^" k ": ", ""); print; exit }' "$1" 2>/dev/null
}

# --- sync -------------------------------------------------------------------------------------------
# The vault is a git repo whose origin lives on the user's server. Sync happens at session boundaries,
# which is when the user moves between machines: pull when a session starts, commit and push when it
# ends. No prompts (BatchMode) and short timeouts, so an offline machine just uses its local copy.

# a vault linked to the server: a git repo with an origin and a first commit (the installer makes both)
brain_repo() {
  [[ -d $BRAIN_DIR/.git ]] && git -C "$BRAIN_DIR" remote get-url origin >/dev/null 2>&1 \
    && git -C "$BRAIN_DIR" rev-parse -q --verify HEAD >/dev/null 2>&1
}

# ssh for the server. The keys live in the Proton Pass agent; a session started from the desktop app
# has no SSH_AUTH_SOCK, so name the agent's socket when it exists. Never prompts.
brain_ssh() {
  local sock="$HOME/.ssh/proton-pass-agent.sock" agent=""
  [[ -S $sock ]] && agent=" -o IdentityAgent=$sock"
  printf 'ssh -o BatchMode=yes -o ConnectTimeout=%s -o ServerAliveInterval=2 -o ServerAliveCountMax=3%s' "${1:-3}" "$agent"
}

brain_git() {
  local t=()
  command -v timeout >/dev/null && t=(timeout 6)
  GIT_SSH_COMMAND="$(brain_ssh 3)" ${t[@]+"${t[@]}"} git -C "$BRAIN_DIR" "$@"
}

# Several hooks can run at the same time. This lock is held only while the vault itself changes (a commit, or the last
# step of a pull), never during network access. It is a link to the number of the process that holds it. A lock whose
# process is gone, or that is ten minutes old, does not count.
brain_lock() {
  local lock="$BRAIN_DIR/.git/brain-vault.lock" pid i
  for ((i = 0; i < 20; i++)); do
    ln -s "$$" "$lock" 2>/dev/null && return 0
    pid="$(readlink "$lock" 2>/dev/null)"
    if [[ -n $pid ]] && { ! kill -0 "$pid" 2>/dev/null || [[ -n $(find "$lock" -mmin +10 2>/dev/null) ]]; }; then
      [[ $(readlink "$lock" 2>/dev/null) == "$pid" ]] && unlink "$lock"
      continue
    fi
    sleep 0.05
  done
  return 1
}

brain_unlock() {
  [[ $(readlink "$BRAIN_DIR/.git/brain-vault.lock" 2>/dev/null) == "$$" ]] && unlink "$BRAIN_DIR/.git/brain-vault.lock"
  return 0
}

# true while the owner is in the middle of a merge or rebase, or not on a branch. The hooks then leave the vault alone.
brain_busy() {
  local d="$BRAIN_DIR/.git"
  [[ -d $d/rebase-merge || -d $d/rebase-apply || -e $d/MERGE_HEAD || -e $d/CHERRY_PICK_HEAD || -e $d/REVERT_HEAD ]] && return 0
  git -C "$BRAIN_DIR" symbolic-ref -q HEAD >/dev/null 2>&1 || return 0
  [[ -n $(git -C "$BRAIN_DIR" ls-files -u 2>/dev/null) ]]
}

# the name of this machine; not every Linux has `hostname`
brain_host() {
  hostname -s 2>/dev/null || uname -n
}

# git with an identity, and without asking for a signature
_brain_git_as() {
  local dir="$1" id=()
  shift
  git -C "$BRAIN_DIR" config user.email >/dev/null || id=(-c user.name=brain -c user.email=brain@localhost)
  git -C "$dir" ${id[@]+"${id[@]}"} -c commit.gpgsign=false "$@"
}

# commit everything the notes changed (Claude's, Obsidian's) so a pull can never trip on them
brain_commit() {
  brain_repo || return 0
  [[ -n $(git -C "$BRAIN_DIR" status --porcelain 2>/dev/null) ]] || return 0
  brain_lock || return 1
  if ! brain_busy && git -C "$BRAIN_DIR" add -A >/dev/null 2>&1; then
    _brain_git_as "$BRAIN_DIR" commit -q -m "brain: $(brain_host) $(date '+%Y-%m-%d %H:%M')" >/dev/null 2>&1
  fi
  brain_unlock
}

# one line per path in the notice file, shown once to the next prompt by brain-prompt.sh. It lives
# inside .git so it is never committed.
brain_notice_add() {
  local f="$BRAIN_DIR/.git/brain-notice"
  [[ -d $BRAIN_DIR/.git ]] || return 0
  grep -qxF -- "$1" "$f" 2>/dev/null || printf '%s\n' "$1" >>"$f"
}

# brain_resolve_conflicts <folder> <server commit> <local commit>: settle the notes a rebase stopped on, in that folder.
# Stage 2 is the server's side and stage 3 the local commit being replayed. Keep the note whose last commit is newer,
# else the one with the newer `updated:` date (local on a tie or no date), and park the other next to it as
# <name>.conflict-<host>.<ext>. A copy that is already there is another conflict's, so it is never written over: the new
# one gets a number. A file deleted on one side keeps the side that still has it.
brain_resolve_conflicts() {
  local dir="$1" server="$2" local_head="$3" f has_ours has_theirs ours theirs od td keep lose dest host tmp ot tt n stem ext
  host="$(brain_host)"
  tmp="$(mktemp -d "${TMPDIR:-/tmp}/brain.XXXXXX")" || return 1
  ours="$tmp/ours"
  theirs="$tmp/theirs"
  while IFS= read -r -d '' f; do
    has_ours="" has_theirs=""
    git -C "$dir" show ":2:$f" >"$ours" 2>/dev/null && has_ours=1
    git -C "$dir" show ":3:$f" >"$theirs" 2>/dev/null && has_theirs=1
    if [[ -z $has_ours && -z $has_theirs ]]; then
      git -C "$dir" rm -q --cached -- "$f" >/dev/null 2>&1 || { rm -rf "$tmp"; return 1; }
      continue
    fi
    if [[ -n $has_ours && -n $has_theirs ]]; then
      ot="$(git -C "$dir" log -1 --format=%ct "$server" -- "$f" 2>/dev/null)"
      tt="$(git -C "$dir" log -1 --format=%ct REBASE_HEAD -- "$f" 2>/dev/null)"
      if [[ $ot =~ ^[0-9]+$ && $tt =~ ^[0-9]+$ && $ot -ne $tt ]]; then
        if (( ot > tt )); then keep="$ours"; lose="$theirs"; else keep="$theirs"; lose="$ours"; fi
      else
        od="$(brain_front "$ours" updated)"
        td="$(brain_front "$theirs" updated)"
        if [[ -n $od && -n $td && $od > $td ]]; then keep="$ours"; lose="$theirs"; else keep="$theirs"; lose="$ours"; fi
      fi
    elif [[ -n $has_theirs ]]; then
      keep="$theirs"; lose=""
    else
      keep="$ours"; lose=""
    fi
    { cp "$keep" "$dir/$f" && git -C "$dir" add -- "$f"; } >/dev/null 2>&1 || { rm -rf "$tmp"; return 1; }
    if [[ -n $lose ]] && ! cmp -s "$keep" "$lose"; then
      if [[ ${f##*/} == *.* ]]; then stem="${f%.*}" ext=".${f##*.}"; else stem="$f" ext=""; fi
      dest="$stem.conflict-$host$ext"
      n=1
      # A copy this same pull made holds an older local version of the note, so that one may be replaced.
      while ! grep -qxF -- "$dest" <<<"$BRAIN_COPIES" && ! cmp -s "$lose" "$dir/$dest" \
        && { [[ -e $dir/$dest ]] || git -C "$dir" cat-file -e "$local_head:$dest" 2>/dev/null; }; do
        n=$((n + 1))
        dest="$stem.conflict-$host-$n$ext"
      done
      { cp "$lose" "$dir/$dest" && git -C "$dir" add -- "$dest"; } >/dev/null 2>&1 || { rm -rf "$tmp"; return 1; }
      BRAIN_COPIES="$BRAIN_COPIES$dest"$'\n'
    fi
  done < <(git -C "$dir" diff --name-only --diff-filter=U -z 2>/dev/null)
  rm -rf "$tmp"
}

# _brain_rebase <folder> <server commit> <local commit>: replay the local commits on the server's, in a checkout of its
# own, so that a session can go on writing in the vault and a machine that dies here leaves the vault as it was.
_brain_rebase() {
  local dir="$1" server="$2" local_head="$3" left
  git -C "$BRAIN_DIR" worktree add -q --detach "$dir" "$local_head" >/dev/null 2>&1 || return 1
  _brain_git_as "$dir" -c rebase.updateRefs=false rebase -q "$server" >/dev/null 2>&1 </dev/null && return 0
  # each local commit can stop once
  left="$(git -C "$dir" rev-list --count "$server..$local_head" 2>/dev/null || echo 0)"
  for ((; left > 0; left--)); do
    [[ -n $(git -C "$dir" ls-files -u 2>/dev/null) ]] || return 1
    brain_resolve_conflicts "$dir" "$server" "$local_head" || return 1
    GIT_EDITOR=true _brain_git_as "$dir" rebase --continue >/dev/null 2>&1 </dev/null && return 0
  done
  return 1
}

# remove the checkouts of pulls that are over, or whose process died. Git removes only folders it made as a checkout.
_brain_clean() {
  local d
  for d in "$BRAIN_DIR"/.git/brain-merge.*; do
    [[ -d $d ]] || continue
    [[ ${d##*.} == "$$" ]] || ! kill -0 "${d##*.}" 2>/dev/null || continue
    git -C "$BRAIN_DIR" worktree remove --force "$d" >/dev/null 2>&1
  done
}

# bring in what the other machines pushed. Offline: silent, with BRAIN_OFFLINE=1. The merged notes are put in the vault
# in one step that refuses to touch a note with edits that are not committed; those are then committed and merged too.
# If that does not work the vault stays as it was, and BRAIN_SYNC_NOTE tells the session.
brain_pull() {
  BRAIN_OFFLINE=""
  brain_repo || return 0
  local br server head new line
  if brain_busy; then
    BRAIN_SYNC_NOTE="Brain sync: the vault is in the middle of a merge or rebase, or not on a branch, so notes are not synced. Tell the user to finish or abort it in $BRAIN_DIR (git status says which)."
    return 0
  fi
  br="$(git -C "$BRAIN_DIR" symbolic-ref -q --short HEAD)" || return 0
  brain_git fetch -q origin "$br" >/dev/null 2>&1 || { BRAIN_OFFLINE=1; return 0; }
  server="$(git -C "$BRAIN_DIR" rev-parse -q --verify "origin/$br" 2>/dev/null)" || return 0
  for _ in 1 2 3 4 5; do
    head="$(git -C "$BRAIN_DIR" rev-parse HEAD)"
    git -C "$BRAIN_DIR" merge-base --is-ancestor "$server" "$head" 2>/dev/null && return 0
    BRAIN_COPIES=""
    new="$server"
    if ! git -C "$BRAIN_DIR" merge-base --is-ancestor "$head" "$server" 2>/dev/null; then
      _brain_clean
      new=""
      _brain_rebase "$BRAIN_DIR/.git/brain-merge.$$" "$server" "$head" \
        && new="$(git -C "$BRAIN_DIR/.git/brain-merge.$$" rev-parse HEAD)"
      _brain_clean
      [[ -n $new ]] || break
    fi
    if brain_lock; then
      if ! brain_busy && [[ $(git -C "$BRAIN_DIR" rev-parse HEAD) == "$head" ]] \
        && git -C "$BRAIN_DIR" reset -q --keep "$new" >/dev/null 2>&1; then
        brain_unlock
        while IFS= read -r line; do
          [[ -n $line ]] && brain_notice_add "conflict: $line"
        done <<<"$BRAIN_COPIES"
        return 0
      fi
      brain_unlock
    fi
    brain_commit
  done
  BRAIN_SYNC_NOTE="Brain sync: the notes of this machine and the server could not be merged; nothing was changed. Tell the user to run: git -C $BRAIN_DIR pull --rebase (and fix the conflict)."
}

# sync in the background: SessionEnd gets 1.5 s, the network can take longer. Skipped when nothing is waiting to go out.
brain_push_bg() {
  brain_repo || return 0
  brain_dirty || return 0
  # shellcheck disable=SC2016 # the inner bash expands it
  BRAIN_DIR="$BRAIN_DIR" nohup bash -c 'source "$1"; brain_sync_now' _ "${BASH_SOURCE[0]}" >/dev/null 2>&1 </dev/null &
  disown 2>/dev/null || true
}

# how many commits the server does not have
brain_ahead() {
  git -C "$BRAIN_DIR" rev-list --count '@{u}..HEAD' 2>/dev/null || echo 1
}

# anything the vault still has to commit or push
brain_dirty() {
  [[ -n $(git -C "$BRAIN_DIR" status --porcelain 2>/dev/null) ]] && return 0
  [[ $(brain_ahead) != 0 ]]
}

# offline is silent, but not for ever: a key that stopped working looks the same as no network. One line when the
# server could not be reached and changes have waited for more than a day.
brain_waiting() {
  local first
  [[ -n ${BRAIN_OFFLINE:-} ]] || return 0
  first="$(git -C "$BRAIN_DIR" log --format=%ct '@{u}..HEAD' 2>/dev/null | tail -1)"
  [[ $first =~ ^[0-9]+$ ]] && (( $(date +%s) - first > 86400 )) || return 0
  echo "Brain sync: the server could not be reached, and $(brain_ahead) commits with notes have waited here for more than a day. Tell the user; if the network is fine, their SSH access to the server is not."
}

# commit, bring in the server's notes, push, all in the foreground. Callers run it detached (brain-sync.sh). When another
# machine pushes in between, it starts over. Notes that cannot be merged leave the vault as it was and return 1, and the
# next prompt says so, once; offline or a failed push is silent.
brain_sync_now() {
  brain_repo || return 0
  local t=() said="$BRAIN_DIR/.git/brain-sync.note"
  command -v timeout >/dev/null && t=(timeout 20)
  for _ in 1 2 3 4 5; do
    brain_commit
    BRAIN_SYNC_NOTE=""
    brain_pull
    if [[ -n $BRAIN_SYNC_NOTE ]]; then
      [[ -r $said && $(<"$said") == "$BRAIN_SYNC_NOTE" ]] || brain_notice_add "sync: $BRAIN_SYNC_NOTE"
      printf '%s\n' "$BRAIN_SYNC_NOTE" >"$said"
      return 1
    fi
    [[ -z $BRAIN_OFFLINE ]] || return 0
    [[ ! -s $said ]] || : >"$said"
    [[ $(brain_ahead) != 0 ]] || return 0
    GIT_SSH_COMMAND="$(brain_ssh 5)" ${t[@]+"${t[@]}"} git -C "$BRAIN_DIR" push -q -u origin HEAD >/dev/null 2>&1 </dev/null && return 0
  done
  return 0
}
