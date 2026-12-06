{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.forge.home.passage;
  renderScript = pkgs.writeScript "render-passage-template" ''
    #!${pkgs.python3}/bin/python3
    ${builtins.readFile ./render.py}
  '';
in
with lib;
{
  options = {
    forge.home.passage = {
      enable = mkOption {
        type = types.bool;
        default = true;
        description = "Enable activation-time passage secret template rendering.";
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
            };
          }
        );
        default = { };
        description = "Files relative to $HOME rendered at activation time using secrets from passage.";
      };
    };
  };

  config = mkIf (cfg.enable && cfg.templates != { }) {
    home.activation.renderPassageTemplates = lib.hm.dag.entryAfter [ "writeBoundary" ] (
      concatStringsSep "\n" (
        mapAttrsToList (
          relPath: tmpl:
          let
            templateFile = pkgs.writeText "passage-template-${baseNameOf relPath}" tmpl.text;
          in
          ''
            ${renderScript} ${escapeShellArg templateFile} "$HOME"/${escapeShellArg relPath} ${escapeShellArg tmpl.mode}
          ''
        ) cfg.templates
      )
    );
  };
}
