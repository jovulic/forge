{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.forge.home.gpgssh;
in
with lib;
{
  options = {
    forge.home.gpgssh = {
      enable = mkOption {
        type = types.bool;
        default = true;
        description = "Enable gpgssh configuration.";
      };
    };
  };
  config = mkIf cfg.enable {
    home.file = {
      ".gnupg/gpg.conf" = {
        source = ./gnupg-gpg.conf;
      };
      ".gnupg/gpg-agent.conf" = {
        source = pkgs.replaceVars ./gnupg-gpg-agent.conf {
          pinentry = "${pkgs.pinentry-qt}";
        };
      };
      ".gnupg/scdaemon.conf" = {
        source = ./gnupg-scdaemon.conf;
      };
      ".ssh/config.d/forge.conf" = {
        source = ./ssh-config;
      };
      ".ssh/id_ed25519" = {
        source = ./ssh-id-ed25519;
      };
    };

    home.activation.ensureSshConfigInclude = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      mkdir -p "$HOME/.ssh/config.d"
      chmod 700 "$HOME/.ssh" "$HOME/.ssh/config.d"
      if [ ! -f "$HOME/.ssh/config" ]; then
        printf 'Include ~/.ssh/config.d/*.conf\n' > "$HOME/.ssh/config"
        chmod 600 "$HOME/.ssh/config"
      elif ! grep -qFx 'Include ~/.ssh/config.d/*.conf' "$HOME/.ssh/config"; then
        printf '\nInclude ~/.ssh/config.d/*.conf\n' >> "$HOME/.ssh/config"
        chmod 600 "$HOME/.ssh/config"
      fi
    '';
  };
}
