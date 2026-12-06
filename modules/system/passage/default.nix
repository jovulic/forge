{
  config,
  lib,
  pkgs,
  mypkgs,
  ...
}:
let
  cfg = config.forge.system.passage;
  # Unset SSH_AUTH_SOCK so age-plugin-yubikey v0.6.0's poke_ssh_agent() does not
  # poke gpg-agent (OpenPGP), which would close PIV and wipe the PIV PIN cache.
  age-plugin-yubikey = pkgs.writeShellScriptBin "age-plugin-yubikey" ''
    unset SSH_AUTH_SOCK
    exec "${mypkgs.age-plugin-yubikey}/bin/age-plugin-yubikey" "$@"
  '';
  passage = (pkgs.passage.override {
    age = mypkgs.age;
  }).overrideAttrs (old: {
    postInstall = ''
      substituteInPlace $out/bin/passage --replace 'PROGRAM="''${0##*/}"' 'PROGRAM=passage'
      wrapProgram $out/bin/passage \
        --prefix PATH : "$extraPath:${lib.makeBinPath [ mypkgs.rage age-plugin-yubikey pkgs.pinentry-qt ]}" \
        --set-default PASSAGE_AGE "${mypkgs.rage}/bin/rage" \
        --set-default PINENTRY_PROGRAM "${pkgs.pinentry-qt}/bin/pinentry" \
        --argv0 "$pname"
    '';
  });
  passage-sync = pkgs.writeScriptBin "passage-sync" ''
    #!${pkgs.python3}/bin/python3
    ${builtins.readFile ./sync.py}
  '';
  manifest = builtins.toJSON (
    lib.mapAttrs (
      target: tmpl: {
        template = "${pkgs.writeText "passage-template-${baseNameOf target}" tmpl.text}";
        inherit (tmpl)
          owner
          group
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
    forge.system.passage = {
      enable = mkOption {
        type = types.bool;
        default = true;
        description = "Enable passage password manager configuration.";
      };
      templates = mkOption {
        type = types.attrsOf (
          types.submodule {
            options = {
              text = mkOption {
                type = types.str;
                description = "Template content containing {{passage:<secret-path>}} placeholders.";
              };
              owner = mkOption {
                type = types.str;
                default = "root";
                description = "Owner of the rendered target file.";
              };
              group = mkOption {
                type = types.str;
                default = "root";
                description = "Group of the rendered target file.";
              };
              mode = mkOption {
                type = types.str;
                default = "0600";
                description = "Octal file permissions for the rendered target file.";
              };
              restartUnits = mkOption {
                type = types.listOf types.str;
                default = [ ];
                description = "Systemd units to restart when this file is updated.";
              };
            };
          }
        );
        default = { };
        description = "Absolute system file paths rendered via `passage-sync` using secrets from passage.";
      };
    };
  };
  config = mkIf cfg.enable {
    assertions = [
      {
        assertion = all (hasPrefix "/") (attrNames cfg.templates);
        message = "All keys in forge.system.passage.templates must be absolute paths starting with '/'.";
      }
    ];

    environment.etc."forge/passage-templates.json".text = manifest;

    environment.systemPackages = [
      passage
      passage-sync
      mypkgs.age
      mypkgs.rage
      age-plugin-yubikey
      (pkgs.writeShellScriptBin "dpassage" ''
        store="''${PASSAGE_DIR:-$HOME/.passage/store}"
        find "$store" -type f -name '*.age' -printf '%P\n' \
          | sed 's/\.age$//' \
          | sort \
          | bemenu \
          | xargs --no-run-if-empty passage show -c
      '')
    ];
  };
}
