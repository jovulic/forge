{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.forge.home.yubikey;
in
with lib;
{
  options = {
    forge.home.yubikey = {
      enable = mkOption {
        type = types.bool;
        default = true;
        description = "Enable yubikey home configuration (touch detector notifications).";
      };
    };
  };
  config = mkIf cfg.enable {
    home.packages = [
      pkgs.yubikey-touch-detector
    ];

    systemd.user.services = {
      yubikey-touch-detector = {
        Install = {
          WantedBy = [ "sway-session.target" ];
        };
        Unit = {
          Description = "Notify when YubiKey is waiting for touch.";
          BindsTo = "sway-session.target";
          After = [
            "sway-session.target"
            "swaync.service"
          ];
        };
        Service = {
          Environment = [
            "PATH=${lib.makeBinPath [ pkgs.gnupg ]}:/run/current-system/sw/bin"
          ];
          ExecStart = "${pkgs.yubikey-touch-detector}/bin/yubikey-touch-detector -libnotify";
          RestartSec = 5;
          Restart = "always";
        };
      };
    };
  };
}
