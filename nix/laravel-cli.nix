# Laravel's own command-line tool, as Laravel builds it. The `laravel` in nixpkgs is another program, the older
# installer written in PHP.
#
# To update: take the new version and the hash of its aarch64-apple-darwin file from
# https://github.com/laravel/cli-releases/releases
# Answer no when `laravel new` offers to update itself: that puts a second copy in ~/.laravel and edits .zshenv.
{ stdenvNoCC, fetchurl }:
stdenvNoCC.mkDerivation rec {
  pname = "laravel-cli";
  version = "0.5.5";

  src = fetchurl {
    url = "https://github.com/laravel/cli-releases/releases/download/v${version}/laravel-cli-aarch64-apple-darwin.tar.xz";
    sha256 = "684a6b83950a8806856b842f44c868ce6c011918049f7c037e2a87289659488a";
  };

  dontConfigure = true;
  dontBuild = true;
  dontFixup = true; # keep the program exactly as it was released, with its signature
  installPhase = "install -Dm755 laravel $out/bin/laravel";

  meta = {
    description = "Laravel's command-line tool";
    homepage = "https://github.com/laravel/cli-releases";
    platforms = [ "aarch64-darwin" ];
    mainProgram = "laravel";
  };
}
