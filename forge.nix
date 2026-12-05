{ pkgs, ... }:
{
  environment.systemPackages = [
    pkgs.nix-search-cli
    pkgs.manix
    (pkgs.writeShellApplication {
      name = "forge";
      runtimeInputs = [
        pkgs.direnv
        pkgs.nix-search-cli
        pkgs.manix
        pkgs.fzf
      ];
      text = builtins.readFile ./forge.sh;
      bashOptions = [
        "errexit"
        "pipefail"
      ];
    })
  ];
}
