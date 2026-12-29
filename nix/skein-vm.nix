# The system supplies Skein. Its per-user state belongs to Home Manager.
{ skein }:
{ pkgs, ... }:
let
  runtime = pkgs.callPackage "${skein}/distro/nixos/package.nix" {
    src = skein;
    version = skein.shortRev or "local";
  };
  root = "${runtime}/share/skein";
in
{
  environment.systemPackages = [ runtime ];
  home-manager.users.dev = { lib, ... }: {
    home.file.".local/share/skein".source = root;
    home.activation.skeinMigrations = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
      run ${root}/distro/nixos/init-migrations.sh
    '';
  };
}
