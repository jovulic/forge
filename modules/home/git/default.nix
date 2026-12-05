{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.forge.home.git;
  gitSshSign = pkgs.writeShellScript "git-ssh-sign" ''
    set -euo pipefail

    is_sign=0
    for arg in "$@"; do
      if [[ "$arg" == "sign" ]]; then
        is_sign=1
        break
      fi
    done

    if [[ "$is_sign" -eq 1 ]]; then
      serial="$(${pkgs.yubikey-manager}/bin/ykman list --serials 2>/dev/null | head -n 1 || true)"
      key=""
      case "$serial" in
        17742648) key="$HOME/.ssh/id_ed25519_sk_rk_primary" ;;
        37277509) key="$HOME/.ssh/id_ed25519_sk_rk_secondary" ;;
      esac

      if [[ -n "$key" && -f "$key" ]]; then
        args=()
        skip_next=0
        for arg in "$@"; do
          if [[ "$skip_next" -eq 1 ]]; then
            skip_next=0
            continue
          fi
          if [[ "$arg" == "-f" ]]; then
            args+=("-f" "$key")
            skip_next=1
          else
            args+=("$arg")
          fi
        done
        exec "${pkgs.openssh}/bin/ssh-keygen" "''${args[@]}"
      fi
    fi

    exec "${pkgs.openssh}/bin/ssh-keygen" "$@"
  '';
in
with lib;
{
  options = {
    forge.home.git = {
      enable = mkOption {
        type = types.bool;
        default = true;
        description = "Enable git configuration.";
      };
    };
  };
  config = mkIf cfg.enable {
    home.file = {
      ".config/git/config" = {
        source = pkgs.replaceVars ./config {
          delta = "${pkgs.delta}";
          git_ssh_sign = "${gitSshSign}";
        };
      };
      ".config/git/config-global" = {
        source = ./config-global;
      };
      ".ssh/allowed_signers" = {
        source = ./allowed-signers;
      };
    };

    programs.lazygit = {
      enable = true;
      settings = {
        git = {
          merging = {
            args = "--no-ff";
          };
        };
      };
    };
  };
}
