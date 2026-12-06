{
  pkgs,
  unstablepkgs,
  mypkgs,
  mylib,
  name,
  home-manager,
  chaotic,
  ...
}:
home-manager.lib.homeManagerConfiguration {
  inherit pkgs;
  extraSpecialArgs = {
    inherit unstablepkgs mypkgs mylib chaotic;
  };
  modules = [
    (
      { mypkgs, ... }:
      {
        nixpkgs.overlays = [
          (import ../../overlays/nix { nix-shell-builtin = mypkgs.nix-shell-builtin; })
        ];
      }
    )
    ../../modules/home
    (
      { ... }:
      {
        forge = {
          home = {
            sway = {
              enable = true;
              configPath = ./config/sway;
            };
            waybar = {
              enable = true;
              configPath = ./config/waybar;
              stylePath = ./config/waybar-style.css;
            };
            plover.enable = false;
            ghostty = {
              settings = {
                font-size = 10;
              };
            };
            alacritty = {
              settings = {
                font = {
                  size = 10;
                };
              };
            };
          };
        };

        # This value determines the Home Manager release that your
        # configuration is compatible with. This helps avoid breakage
        # when a new Home Manager release introduces backwards
        # incompatible changes.
        #
        # You can update Home Manager without changing this value. See
        # the Home Manager release notes for a list of state version
        # changes in each release.
        home.stateVersion = "22.05";
      }
    )
  ];
}
