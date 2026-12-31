#!/usr/bin/env bash
# Tests for bootstrap.sh on Linux: which installer each system gets, and that SkeinOS gets none.
# Uses a throwaway home and copy of the repository, with stand-ins for uname, os-release and the installers.
# Run it on a Mac or on Linux: tests/linux-bootstrap.sh
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(cd "$(mktemp -d)" && pwd -P)"
trap 'rm -rf "${TMP:?}"' EXIT
failed=0

expect() { if [[ $3 == *"$2"* ]]; then echo "ok    $1"; else echo "FAIL  $1: no \"$2\" in:"; echo "$3"; failed=1; fi; }
reject() { if [[ $3 != *"$2"* ]]; then echo "ok    $1"; else echo "FAIL  $1: found \"$2\" in:"; echo "$3"; failed=1; fi; }

# the system's own bash where there is one: on a Mac that is 3.2
bash=/bin/bash
[[ -x $bash ]] || bash="$(command -v bash)"

mkdir -p "$TMP/bin" "$TMP/repo/lib" "$TMP/repo/linux/arch" "$TMP/repo/linux/fedora"
cp "$ROOT/bootstrap.sh" "$TMP/repo/"
cp "$ROOT/lib/profile.sh" "$ROOT/lib/log.sh" "$TMP/repo/lib/"
# the real one asks on /dev/tty and reads the keyring
cat >"$TMP/repo/lib/secrets.sh" <<'EOT'
prompt_for_secrets() { echo "asked for tokens"; }
print_secret_instructions() { :; }
EOT
for distro in arch fedora; do
  printf '#!/usr/bin/env bash\necho "installer:%s"\n' "$distro" >"$TMP/repo/linux/$distro/install.sh"
done
cat >"$TMP/bin/uname" <<'EOT'
#!/usr/bin/env bash
echo "${KERNEL:-Linux}"
EOT
# reads the made-up file wherever /etc/os-release is asked for
cat >"$TMP/bin/awk" <<EOT
#!/usr/bin/env bash
args=()
for arg; do [[ \$arg != /etc/os-release ]] || arg="$TMP/os-release"; args+=("\$arg"); done
exec "$(command -v awk)" "\${args[@]}"
EOT
chmod +x "$TMP/bin/uname" "$TMP/bin/awk" "$TMP/repo/linux/arch/install.sh" "$TMP/repo/linux/fedora/install.sh"

# run HOME_NAME OS_RELEASE [OPTION...]; a fresh home each time. Prints the output, the exit code and
# how much is new in the home.
run() {
  local home="$TMP/homes/$1"
  printf '%b' "$2" >"$TMP/os-release"
  shift 2
  mkdir -p "$home"
  env -u XDG_STATE_HOME HOME="$home" DOTFILES_PROFILE=apps PATH="$TMP/bin:$PATH" \
    "$bash" "$TMP/repo/bootstrap.sh" "$@" </dev/null 2>&1
  echo "exit:$?"
  echo "new files:$(find "$home" -mindepth 1 | wc -l | tr -d ' ')"
}

for option in "" --dry-run; do
  out="$(run "nixos$option" 'NAME=NixOS\nID=nixos\n' ${option:+"$option"})"
  name="nixos ${option:-alone}"
  expect "$name fails" "exit:1" "$out"
  expect "$name names the command" "nixos-rebuild" "$out"
  reject "$name asks nothing" "asked for tokens" "$out"
  reject "$name runs no installer" "installer:" "$out"
  expect "$name leaves the home alone" "new files:0" "$out"
done

expect "Fedora gets its installer" "installer:fedora" "$(run fedora 'ID=fedora\n')"
expect "so does a Fedora-like system" "installer:fedora" "$(run like 'ID=other\nID_LIKE="rhel fedora"\n')"
expect "Arch gets its installer" "installer:arch" "$(run arch 'ID=arch\n')"
out="$(run nobara 'ID=nobara\nID_LIKE=fedora\n')"
expect "Nobara is refused" "not supported" "$out"
expect "and fails" "exit:1" "$out"
reject "and runs no installer" "installer:" "$out"
expect "an option elsewhere is still refused" "exit:2" "$(run option 'ID=arch\n' --dry-run)"
expect "another system is still unsupported" "Unsupported OS: FreeBSD" "$(KERNEL=FreeBSD run bsd 'ID=nixos\n')"

exit "$failed"
