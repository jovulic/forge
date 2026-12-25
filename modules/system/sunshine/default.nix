{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.forge.system.sunshine;
  settingsFormat = pkgs.formats.keyValue { };
in
with lib;
{
  options = {
    forge.system.sunshine = {
      enable = mkOption {
        type = types.bool;
        default = false;
        description = "Enable Sunshine game streaming host configuration.";
      };

      settings = mkOption {
        type = settingsFormat.type;
        default = { };
        description = "Sunshine settings written to `sunshine.conf` via `services.sunshine.settings`.";
      };

      applications = mkOption {
        type = types.submodule {
          options = {
            env = mkOption {
              type = types.attrsOf types.str;
              default = { };
              description = "Environment variables set for Sunshine applications.";
            };
            apps = mkOption {
              type = types.listOf types.attrs;
              default = [ ];
              description = "Applications exposed by Sunshine to Moonlight clients.";
            };
          };
        };
        default = { };
        description = "Sunshine applications written to `apps.json` via `services.sunshine.applications`.";
      };
    };
  };

  config = mkIf cfg.enable {
    # Note: Upstream `services.sunshine` automatically handles:
    # - `environment.systemPackages` (installs `pkgs.sunshine`)
    # - `hardware.uinput.enable = true` and Sunshine udev rules (`services.udev.packages`)
    # - `services.avahi` mDNS service publishing (merges with network/print modules)
    #
    # When `settings` or `applications.apps` are set, NixOS passes a generated
    # config file from `/nix/store` (making those web UI tabs read-only). Web UI
    # admin credentials and paired clients are stored separately in
    # `~/.config/sunshine/sunshine_state.json` and remain writable.
    services.sunshine = {
      enable = true;
      autoStart = true;
      capSysAdmin = true;
      openFirewall = true;
      settings = cfg.settings;
      applications = cfg.applications;
    };

    # Ensure `me` has reliable `/dev/uinput` and input device permissions across
    # sessions for virtual keyboard, mouse, and gamepad injection under Sway.
    users.users.me.extraGroups = mkIf config.forge.system.user.enable [
      "uinput"
      "input"
    ];
  };
}
