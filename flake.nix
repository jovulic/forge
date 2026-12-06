{
  description = "Where I shape my machines.";

  inputs = {
    flake-parts.url = "github:hercules-ci/flake-parts";
    nixpkgs.url = "nixpkgs/nixos-26.05";
    home-manager = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixpkgs-unstable.url = "nixpkgs/nixos-unstable";
    home-manager-unstable = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    lanzaboote = {
      url = "github:nix-community/lanzaboote/v1.2.0";
      inputs.nixpkgs.follows = "nixpkgs-unstable";
    };
    chaotic = {
      url = "github:chaotic-cx/nyx/nyxpkgs-unstable";
    };
  };

  outputs =
    inputs@{ flake-parts, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [
        "x86_64-linux"
      ];

      perSystem =
        {
          config,
          pkgs,
          system,
          ...
        }:
        {
          devShells.default =
            let
              cli = pkgs.writeShellApplication {
                name = "cli";
                runtimeInputs = [ pkgs.figlet ];
                text = builtins.readFile ./cli/cli;
                bashOptions = [
                  "errexit"
                  "pipefail"
                ];
              };
            in
            pkgs.mkShell {
              packages = [
                pkgs.bashly
                pkgs.figlet
                cli
                pkgs.bash # added so bash works within direnv
              ];
            };
        };

      flake =
        let
          mylib = import ./lib { lib = inputs.nixpkgs.lib; };

          # Helper for creating our custom callPackage logic based on standard instantiation
          mkCallPackage =
            system:
            let
              pkgs = import inputs.nixpkgs {
                inherit system;
                config.allowUnfree = true;
              };
              unstablepkgs = import inputs.nixpkgs-unstable {
                inherit system;
                config.allowUnfree = true;
              };
              mypkgs = pkgs.callPackage ./pkgs { };
            in
            inputs.nixpkgs.lib.callPackageWith {
              inherit
                pkgs
                unstablepkgs
                mypkgs
                mylib
                system
                ;
              nixpkgs = inputs.nixpkgs;
            };

          callPackageLinux = mkCallPackage "x86_64-linux";
        in
        {
          homeConfigurations = {
            "me@licious" = callPackageLinux ./hosts/licious/home.nix {
              name = "licious";
              home-manager = inputs.home-manager;
              chaotic = inputs.chaotic;
            };
            "me@expert" = callPackageLinux ./hosts/expert/home.nix {
              name = "expert";
              home-manager = inputs.home-manager;
              chaotic = inputs.chaotic;
            };
          };

          nixosConfigurations = {
            licious =
              let
                system = "x86_64-linux";
                pkgs = import inputs.nixpkgs {
                  inherit system;
                  config = {
                    allowUnfree = true;
                    rocmSupport = true;
                  };
                };
                unstablepkgs = import inputs.nixpkgs-unstable {
                  inherit system;
                  config = {
                    allowUnfree = true;
                    rocmSupport = true;
                  };
                };
                mypkgs = pkgs.callPackage ./pkgs {
                  config = {
                    rocmSupport = true;
                  };
                };
                callPackage = inputs.nixpkgs.lib.callPackageWith {
                  inherit
                    pkgs
                    unstablepkgs
                    mypkgs
                    mylib
                    system
                    ;
                  nixpkgs = inputs.nixpkgs;
                };
              in
              callPackage ./hosts/licious/system.nix {
                inherit system;
                nixpkgs = inputs.nixpkgs;
                lanzaboote = inputs.lanzaboote;
                chaotic = inputs.chaotic;
              };

            expert = callPackageLinux ./hosts/expert/system.nix {
              chaotic = inputs.chaotic;
            };

            test = callPackageLinux ./hosts/test/system.nix {
              chaotic = inputs.chaotic;
            };
          };
        };
    };
}
