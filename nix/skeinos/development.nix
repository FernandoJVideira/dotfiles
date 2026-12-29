{ config, lib, pkgs, ... }:
{
  options.skein.development.enable = lib.mkEnableOption "the SkeinOS development tools" // {
    default = lib.elem config.skein.profile [ "work-development" "hybrid" ];
    defaultText = lib.literalExpression ''builtins.elem config.skein.profile [ "work-development" "hybrid" ]'';
  };

  config = lib.mkIf config.skein.development.enable {
    nixpkgs.config.allowUnfreePredicate = pkg: lib.getName pkg == "obsidian";

    # Docker includes the Compose plugin. Keep the daemon in the user session.
    virtualisation.docker.rootless = {
      enable = true;
      setSocketVariable = true;
    };

    # Keep one java and javac on PATH. Projects can select 17 via JAVA17_HOME.
    environment.variables = {
      JAVA_HOME = pkgs.temurin-bin-27.home;
      JAVA17_HOME = pkgs.temurin-bin-17.home;
      DOTNET_ROOT = "${pkgs.dotnet-sdk_10}/share/dotnet";
    };

    environment.systemPackages = with pkgs; [
      zed-editor
      go
      nodejs_26
      pnpm
      typescript
      temurin-bin-27
      dotnet-sdk_10
      conda

      gh
      just
      shellcheck
      cloudflared
      go-migrate
      air
      mockgen
      sqlc
      gopls
      typescript-language-server

      obsidian
      onlyoffice-desktopeditors
      element-desktop
      localsend
      proton-pass-cli
    ];
  };
}
