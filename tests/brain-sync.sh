#!/usr/bin/env bash
# Two machines that write to the Brain at once lose nothing. Every vault here is a throwaway one, with a bare repository
# as the server. Run: bash tests/brain-sync.sh
# shellcheck disable=SC2016 # the machines expand the commands, not this script
set -uo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
lib="${BRAIN_LIB:-$here/common/.claude/hooks/brain-lib.sh}"
top="$(mktemp -d "${TMPDIR:-/tmp}/brain-sync-test.XXXXXX")"
trap 'rm -rf "$top" 2>/dev/null || { sleep 1; rm -rf "$top"; }' EXIT
export HOME="$top/home" GIT_CONFIG_GLOBAL="$top/gitconfig" GIT_CONFIG_NOSYSTEM=1
mkdir -p "$HOME"
printf '[user]\n\tname = t\n\temail = t@t\n[init]\n\tdefaultBranch = main\n' >"$GIT_CONFIG_GLOBAL"
unset GIT_DIR GIT_WORK_TREE BRAIN_DIR

fail=0
ok() { # ok <name> <command...>
  local name="$1"
  shift
  if "$@"; then echo "ok   $name"; else echo "FAIL $name"; fail=1; fi
}
# on <machine> <commands>: run them with the library of the hooks, as that machine
on() {
  BRAIN_DIR="$root/$1" HOST="$1" bash -c 'hostname() { echo "$HOST"; }; source "$1"; cd "$BRAIN_DIR" || exit 1; eval "$2"' _ "$lib" "$2"
}
sync() { local m; for m in "$@"; do on "$m" brain_sync_now; done; }
new() { # new <name>: a server and the machines a and b, with the same notes
  root="$top/$1"
  mkdir -p "$root"
  git init -q --bare "$root/server.git"
  git clone -q "$root/server.git" "$root/a" 2>/dev/null
  mkdir -p "$root/a/projects/x"
  printf 'decisions.md merge=union\n' >"$root/a/.gitattributes"
  printf 'top\n\nmiddle\n\nbottom\n' >"$root/a/projects/x/brief.md"
  printf -- '- 2026-01-01 | first\n' >"$root/a/projects/x/decisions.md"
  git -C "$root/a" add -A && git -C "$root/a" commit -qm init && git -C "$root/a" push -q -u origin HEAD
  git clone -q "$root/server.git" "$root/b"
}
somewhere() { grep -rqF --exclude-dir=.git -- "$2" "$root/$1"; } # somewhere <machine> <text>
both() { somewhere a "$1" && somewhere b "$1"; }
same() { [[ -z "$(git -C "$root/a" status --porcelain)$(git -C "$root/b" status --porcelain)" ]] \
  && [[ "$(git -C "$root/a" rev-parse 'HEAD^{tree}')" == "$(git -C "$root/b" rev-parse 'HEAD^{tree}')" ]] \
  && [[ "$(git -C "$root/a" rev-parse main)" == "$(git -C "$root/server.git" rev-parse main)" ]]; }
no_markers() { ! grep -rqE --exclude-dir=.git '^(<<<<<<<|>>>>>>>)' "$root/a" "$root/b"; }
copies() { find "$root/$1" -name '*.conflict-*' -not -path '*/.git/*' | wc -l | tr -d ' '; }
whole() { ok "$1: both machines have the same notes" same; ok "$1: no conflict markers" no_markers; }
brief=projects/x/brief.md

new different
echo one >"$root/a/projects/x/one.md"
echo two >"$root/b/projects/x/two.md"
echo 'late a' >>"$root/a/projects/x/decisions.md"
echo 'late b' >>"$root/b/projects/x/decisions.md"
sync a b a
for t in one two 'late a' 'late b'; do ok "different notes, and lines of decisions.md: $t" both "$t"; done
ok "different notes: no conflict copy" test "$(copies a)" = 0
whole "different notes"

new note
echo 'from a' >"$root/a/$brief"
sync a
sleep 1
echo 'from b' >"$root/b/$brief"
sync b a
ok "same note: the later one is kept" grep -qx 'from b' "$root/a/$brief"
ok "same note: the other one is beside it" grep -qx 'from a' "$root/a/projects/x/brief.conflict-b.md"
whole "same note"
echo 'again a' >"$root/a/$brief"
sync a
sleep 1
echo 'again b' >"$root/b/$brief"
sync b a
for t in 'from a' 'again a' 'again b'; do ok "same note, again, before the first copy is dealt with: $t" both "$t"; done
whole "same note again"

new deleted
rm "$root/a/$brief"
sync a
echo 'still needed' >>"$root/b/$brief"
sync b a
ok "deleted on one machine, changed on the other: kept" both 'still needed'
whole "deleted"

new accents
echo x >"$root/a/projects/x/decisão é.md"
sync a b
echo 'de a' >"$root/a/projects/x/decisão é.md"
echo 'de b' >"$root/b/projects/x/decisão é.md"
sync a b a
ok "a name with accents: a" both 'de a'
ok "a name with accents: b" both 'de b'
whole "accents"

# A session writes while the notes of both machines are being merged.
new during
echo 'from a' >"$root/a/$brief"
echo 'other' >"$root/a/projects/x/other.md"
sync a
echo 'from b' >"$root/b/$brief"
echo 'mine' >"$root/b/projects/x/mine.md"
on b 'brain_commit
  eval "real() $(declare -f brain_resolve_conflicts | tail -n +2)"
  brain_resolve_conflicts() {
    echo "written meanwhile" >>projects/x/decisions.md
    echo "also mine" >>projects/x/mine.md
    echo "new meanwhile" >projects/x/new.md
    real "$@"
  }
  brain_sync_now'
sync b a b
for t in 'from a' 'from b' 'written meanwhile' 'also mine' 'new meanwhile'; do ok "written during a sync: $t" both "$t"; done
whole "during"

# The same with a file that the other machine changed too, so that the merge would overwrite it.
new overlap
echo 'new in a' >"$root/a/projects/x/same.md"
echo 'from a' >"$root/a/$brief"
sync a
on b 'eval "real() $(declare -f brain_git | tail -n +2)"
  brain_git() { real "$@"; local s=$?; echo "new in b" >projects/x/same.md; echo "edit in b" >projects/x/brief.md; return $s; }
  brain_sync_now'
sync b a b
for t in 'new in a' 'from a' 'new in b' 'edit in b'; do ok "written over a note that arrives: $t" both "$t"; done
whole "overlap"

# The machine goes off in the middle of a merge.
new killed
echo 'from a' >"$root/a/$brief"
sync a
echo 'from b' >"$root/b/$brief"
on b 'brain_resolve_conflicts() { kill -9 $$; }; brain_sync_now' >/dev/null 2>&1
echo 'after the crash' >"$root/b/projects/x/after.md"
sync b a b
for t in 'from a' 'from b' 'after the crash'; do ok "killed during a sync: $t" both "$t"; done
whole "killed"

# The other machine pushes between our pull and our push.
new race
echo 'from b' >"$root/b/projects/x/b.md"
on b brain_commit
echo 'from a' >"$root/a/projects/x/a.md"
printf '#!/bin/sh\n[ -e "%s/done" ] && exit 0\n: >"%s/done"\nunset GIT_DIR\ngit -C "%s/b" push -q origin HEAD\n' "$root" "$root" "$root" >"$root/a/.git/hooks/pre-push"
chmod +x "$root/a/.git/hooks/pre-push"
sync a
ok "a refused push is tried again at once" test "$(git -C "$root/a" rev-parse HEAD)" = "$(git -C "$root/server.git" rev-parse main)"
sync b
ok "both pushed at once: a" both 'from a'
ok "both pushed at once: b" both 'from b'
whole "race"

new offline
mv "$root/server.git" "$root/away.git"
echo 'offline a' >"$root/a/$brief"
echo 'offline b' >"$root/b/$brief"
sync a b
ok "offline: the note is there" somewhere a 'offline a'
mv "$root/away.git" "$root/server.git"
sync a b a
ok "back online: a" both 'offline a'
ok "back online: b" both 'offline b'
whole "offline"

# A day offline: many commits of the same note, more than one pull used to be able to replay.
new long
echo 'from a' >"$root/a/$brief"
sync a
for i in $(seq 1 30); do echo "b $i" >>"$root/b/$brief"; on b brain_commit; done
sync b a
ok "thirty commits of one note: a" both 'from a'
ok "thirty commits of one note: b" both 'b 30'
ok "thirty commits of one note: one conflict copy" test "$(copies a)" = 1
whole "long"

# The owner is in the middle of a merge of their own.
new busy
echo 'from a' >"$root/a/$brief"
sync a
echo 'from b' >"$root/b/$brief"
git -C "$root/b" commit -qam mine
git -C "$root/b" pull -q --rebase >/dev/null 2>&1
before="$(git -C "$root/b" status --porcelain; cat "$root/b/$brief")"
note="$(on b 'brain_sync_now; echo "$? $BRAIN_SYNC_NOTE"')"
ok "a merge of the owner is left alone" test "$before" = "$(git -C "$root/b" status --porcelain; cat "$root/b/$brief")"
ok "a merge of the owner is reported" grep -q '^1 Brain sync:' <<<"$note"

# Many writes on both machines, with several syncs of each running at the same time. Every line has to end up somewhere.
new storm
write() { # write <machine>
  local i f
  for i in 1 2 3 4 5 6 7 8 9 10 11 12; do
    for f in brief.md decisions.md "only-$1.md"; do echo "line $1 $i $f" >>"$root/$1/projects/x/$f"; done
    on "$1" brain_sync_now &
    (( i % 3 )) || on "$1" 'brain_commit; brain_pull' &
    sleep 0.3
  done
  wait
}
write a & write b &
wait
sync a b a b a
missing=""
for m in a b; do for i in 1 2 3 4 5 6 7 8 9 10 11 12; do for f in brief.md decisions.md "only-$m.md"; do
  both "line $m $i $f" || missing="$missing [$m $i $f]"
done; done; done
ok "many writes at once: every line is there$missing" test -z "$missing"
whole "storm"
ok "nothing is left behind in .git" test -z "$(find "$root/a/.git" "$root/b/.git" -maxdepth 1 -name 'brain-merge.*')"

# What the hooks themselves do and say. The worker of the prompt hook runs in the foreground here.
hooks="$(dirname "$lib")"
prompt() { printf '{"cwd":"%s"}' "$root" | BRAIN_DIR="$root/$1" BRAIN_FETCH_INTERVAL=99999 bash "$hooks/brain-prompt.sh"; }
worker() { BRAIN_DIR="$root/$1" bash "$hooks/brain-prompt.sh" --worker "$root"; }
new hooks
date +%s >"$root/b/.git/brain-fetch.stamp"
echo 'left behind' >"$root/b/projects/x/left.md"
on b brain_commit
worker b
ok "a prompt pushes what an earlier push left behind" test "$(git -C "$root/b" rev-parse HEAD)" = "$(git -C "$root/server.git" rev-parse main)"
mkdir -p "$root/a/knowledge"
echo 'from a' >"$root/a/knowledge/página.md"
sync a
mkdir -p "$root/b/knowledge"
echo 'own' >"$root/b/knowledge/own.md"
worker b
said="$(prompt b)"
ok "a prompt names the note of the other machine" grep -q 'knowledge/página.md' <<<"$said"
ok "a prompt does not name this machine's own note" test -z "$(grep 'own.md' <<<"$said")"
ok "a prompt says it once" test -z "$(prompt b)"
git -C "$root/b" checkout -q --detach
worker b
ok "a vault without a branch is reported" grep -q 'not on a branch' <<<"$(prompt b)"
worker b
ok "and only once" test -z "$(prompt b)"
git -C "$root/b" checkout -q main
worker b
git -C "$root/b" checkout -q --detach
worker b
ok "and again when it comes back after a good sync" grep -q 'not on a branch' <<<"$(prompt b)"
git -C "$root/b" checkout -q main

# a session ends on one machine just after the other pushed
echo 'end a' >"$root/a/projects/x/end-a.md"
sync a
echo 'end b' >"$root/b/projects/x/end-b.md"
echo '{}' | BRAIN_DIR="$root/b" bash "$hooks/brain-end.sh"
for _ in $(seq 1 50); do git -C "$root/server.git" cat-file -e main:projects/x/end-b.md 2>/dev/null && break; sleep 0.2; done
ok "the end of a session merges before it pushes" git -C "$root/server.git" cat-file -e main:projects/x/end-b.md

start() { printf '{"source":"startup","cwd":"%s"}' "$root" | BRAIN_DIR="$root/$1" bash "$hooks/brain-start.sh"; }
mv "$root/server.git" "$root/away.git"
echo 'waiting' >"$root/b/projects/x/waiting.md"
ok "offline for a moment is silent" test -z "$(start b | grep 'could not be reached')"
git -C "$root/b" add -A
GIT_COMMITTER_DATE='2026-01-01T00:00:00' git -C "$root/b" commit -q --amend --no-edit --allow-empty
ok "waiting for more than a day is reported" grep -q 'could not be reached' <<<"$(start b)"
mv "$root/away.git" "$root/server.git"
sleep 1

# One machine replaces a decision while the other adds one right after it. Both lines stay; `brain check` reports the old
# one that came back without its mark.
new superseded
printf -- '- 2026-01-01 | first (superseded by 2026-02-02)\n- 2026-02-02 | second\n' >"$root/a/projects/x/decisions.md"
sync a
printf -- '- 2026-02-03 | third\n' >>"$root/b/projects/x/decisions.md"
sync b a
for t in 'first (superseded by 2026-02-02)' second third; do ok "a decision is replaced while another is added: $t" both "$t"; done

exit "$fail"
