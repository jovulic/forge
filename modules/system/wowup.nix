{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.forge.system.wowup;
in
with lib;
{
  options = {
    forge.system.wowup = {
      enable = mkOption {
        type = types.bool;
        default = false;
        description = "Enable wowup configuration.";
      };
    };
  };
  config = mkIf cfg.enable {
    environment.systemPackages = [
      pkgs.wowup-cf
    ];
  };
}
