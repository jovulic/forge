{
  config,
  lib,
  pkgs,
  mypkgs,
  ...
}:
let
  cfg = config.forge.system.passage;
  passage = (pkgs.passage.override {
    age = mypkgs.age;
  }).overrideAttrs (old: {
    postInstall = ''
      substituteInPlace $out/bin/passage --replace 'PROGRAM="''${0##*/}"' 'PROGRAM=passage'
      wrapProgram $out/bin/passage \
        --prefix PATH : "$extraPath:${lib.makeBinPath [ mypkgs.rage mypkgs.age-plugin-yubikey pkgs.pinentry-qt ]}" \
        --set-default PASSAGE_AGE "${mypkgs.rage}/bin/rage" \
        --set-default PINENTRY_PROGRAM "${pkgs.pinentry-qt}/bin/pinentry" \
        --argv0 "$pname"
    '';
  });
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
    };
  };
  config = mkIf cfg.enable {
    environment.systemPackages = [
      passage
      mypkgs.age
      mypkgs.rage
      mypkgs.age-plugin-yubikey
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
