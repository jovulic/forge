{
  config,
  lib,
  ...
}:
let
  cfg = config.forge.system.nixpkgs;
in
with lib;
{
  options = {
    forge.system.nixpkgs = {
      enable = mkOption {
        type = types.bool;
        default = true;
        description = "Enable nixpkgs configuration.";
      };
    };
  };
  config = mkIf cfg.enable {
    nixpkgs = {
      config = {
        allowUnfreePredicate =
          (
            lib: pkg:
            builtins.elem (lib.getName pkg) [
              "discord"
              "discord-unwrapped"
              "google-chrome"
              "hd2arsenal"
              "via"
              "steam"
              "steam-original"
              "steam-run"
              "steam-unwrapped"
              "obsidian"
              "ventoy"
              "rar"
              "unrar"
              "proton-cachyos"
              "proton-cachyos-x86-64-v3"
              "wowup-cf"
            ]
          )
            lib;
        permittedInsecurePackages = [
          # - Ventoy uses binary blobs which can't be trusted to be free of malware or compliant to their licenses.
          # https://github.com/NixOS/nixpkgs/issues/404663
          #
          # See the following Issues for context:
          # https://github.com/ventoy/Ventoy/issues/2795
          # https://github.com/ventoy/Ventoy/issues/3224
          "ventoy-1.1.12"
        ];
      };
    };
  };
}
