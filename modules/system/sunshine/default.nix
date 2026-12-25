{
  config,
  lib,
  ...
}:
let
  cfg = config.forge.system.sunshine;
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
    };
  };

  config = mkIf cfg.enable {
    # NOTE: Upstream `services.sunshine` automatically handles:
    # - `environment.systemPackages` (installs `pkgs.sunshine`)
    # - `hardware.uinput.enable = true` and Sunshine udev rules (`services.udev.packages`)
    # - `services.avahi` mDNS service publishing (merges with network/print modules)
    #
    # Intentionally leave `settings` and `applications` unset here: upstream
    # NixOS passes a read-only Nix store `sunshine.conf` when either is set,
    # which disables editing settings and apps via the web UI (https://localhost:47990).
    services.sunshine = {
      enable = true;
      autoStart = true;
      capSysAdmin = true;
      openFirewall = true;
    };

    # Ensure `me` has reliable `/dev/uinput` and input device permissions across
    # sessions for virtual keyboard, mouse, and gamepad injection under Sway.
    users.users.me.extraGroups = mkIf config.forge.system.user.enable [
      "uinput"
      "input"
    ];
  };
}
