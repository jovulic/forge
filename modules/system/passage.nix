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
