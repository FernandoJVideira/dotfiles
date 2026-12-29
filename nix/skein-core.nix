{ pkgs, skein }:
let
  core = pkgs.callPackage "${skein}/core/package.nix" { };
in
# The pinned tests create fake agents with an isolated PATH. The Linux
# sandbox supplies /bin/sh, but cat and sleep live in the store.
if pkgs.stdenv.hostPlatform.isLinux then
  core.overrideAttrs {
    postPatch = ''
      substituteInPlace agents_test.go run_test.go start_test.go \
        --replace-fail /bin/sleep ${pkgs.coreutils}/bin/sleep
      substituteInPlace run_test.go start_test.go \
        --replace-fail /bin/cat ${pkgs.coreutils}/bin/cat
    '';
  }
else
  core
