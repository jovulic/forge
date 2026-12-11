{ pkgs, ... }:
let
  passage-sync = pkgs.callPackage ./passage-sync { };
  nix-shell-builtin = pkgs.callPackage ./nix-shell-builtin { };
  mcp-hub = pkgs.callPackage ./mcp-hub { };
  plover = pkgs.callPackage ./plover { };
  hd2arsenal = pkgs.callPackage ./hd2arsenal { };
  jackify = pkgs.callPackage ./jackify { };
  volt-gui = pkgs.callPackage ./volt-gui { };
  typescript-svelte-plugin = pkgs.callPackage ./typescript-svelte-plugin { };
in
{
  inherit passage-sync;
  inherit nix-shell-builtin;
  inherit mcp-hub;
  inherit plover;
  inherit hd2arsenal;
  inherit jackify;
  inherit volt-gui;
  inherit typescript-svelte-plugin;
}
