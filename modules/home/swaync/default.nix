{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.forge.home.swaync;
in
with lib;
{
  options = {
    forge.home.swaync = {
      enable = mkOption {
        type = types.bool;
        default = true;
        description = "Enable SwayNotificationCenter (swaync) configuration.";
      };
    };
  };

  config = mkIf cfg.enable {
    home.packages = [
      pkgs.swaynotificationcenter
    ];

    home.file = {
      ".config/swaync/config.json" = {
        onChange = ''
          ${pkgs.swaynotificationcenter}/bin/swaync-client --reload-config || true
        '';
        source = ./config.json;
      };
      ".config/swaync/style.css" = {
        onChange = ''
          ${pkgs.swaynotificationcenter}/bin/swaync-client --reload-css || true
        '';
        source = ./style.css;
      };
    };

    systemd.user.services = {
      swaync = {
        Install = {
          WantedBy = [ "sway-session.target" ];
        };
        Unit = {
          Description = "Notification daemon with SwayNotificationCenter.";
          BindsTo = "sway-session.target";
          After = "sway-session.target";
        };
        Service = {
          ExecStart = "${pkgs.swaynotificationcenter}/bin/swaync";
          RestartSec = 5;
          Restart = "always";
        };
      };
    };
  };
}
