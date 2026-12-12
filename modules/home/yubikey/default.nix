{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.forge.home.yubikey;

  yubikey-piv-touch-detector = pkgs.writeShellApplication {
    name = "yubikey-piv-touch-detector";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.glib.bin
      pkgs.procps
    ];
    text = builtins.readFile ./yubikey-piv-touch-detector.sh;
  };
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
          ExecStart = "${pkgs.yubikey-touch-detector}/bin/yubikey-touch-detector --notify";
          RestartSec = 5;
          Restart = "always";
        };
      };

      yubikey-piv-touch-detector = {
        Install = {
          WantedBy = [ "sway-session.target" ];
        };
        Unit = {
          Description = "Notify when YubiKey PIV (age-plugin-yubikey) is waiting for touch.";
          BindsTo = "sway-session.target";
          After = [
            "sway-session.target"
            "swaync.service"
          ];
        };
        Service = {
          ExecStart = "${yubikey-piv-touch-detector}/bin/yubikey-piv-touch-detector";
          RestartSec = 5;
          Restart = "always";
        };
      };
    };
  };
}
