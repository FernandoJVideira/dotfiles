{ lib, ... }:
{
  options.skein.ai.enable = lib.mkEnableOption "Skein AI integration without installing an agent";
}
