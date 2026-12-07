{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.forge.home.passage;
  manifest = builtins.toJSON (
    lib.mapAttrs (
      relPath: tmpl: {
        template = "${pkgs.writeText "passage-template-${baseNameOf relPath}" tmpl.text}";
        inherit (tmpl)
          mode
          restartUnits
          ;
      }
    ) cfg.templates
  );
in
with lib;
{
  options = {
    forge.home.passage = {
      enable = mkOption {
        type = types.bool;
        default = true;
        description = "Enable passage secret template manifest generation.";
      };
      templates = mkOption {
        type = types.attrsOf (
          types.submodule {
            options = {
              text = mkOption {
                type = types.str;
                description = "Template content containing {{passage:<secret-path>}} placeholders.";
              };
              mode = mkOption {
                type = types.str;
                default = "0600";
                description = "Octal file permissions for the rendered target file.";
              };
              restartUnits = mkOption {
                type = types.listOf types.str;
                default = [ ];
                description = "User systemd units to restart when this file is updated.";
              };
            };
          }
        );
        default = { };
        description = "Files relative to $HOME rendered via `passage-sync` using secrets from passage.";
      };
    };
  };

  config = mkIf cfg.enable {
    xdg.configFile."forge/passage-templates.json".text = manifest;
  };
}
