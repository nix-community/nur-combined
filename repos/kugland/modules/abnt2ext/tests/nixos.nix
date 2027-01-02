# Evaluation tests of the NixOS module.
{ pkgs }:
let
  inherit (pkgs) lib;

  abnt2ext = pkgs.callPackage ../../../pkgs/abnt2ext { };
  consoleMap = "${abnt2ext}/share/keymaps/i386/qwerty/abnt2ext.map";

  eval =
    cfg:
    (import "${pkgs.path}/nixos/lib/eval-config.nix" {
      system = null;
      modules = [
        ../.
        {
          nixpkgs.pkgs = pkgs;
          system.stateVersion = lib.trivial.release;
        }
        cfg
      ];
    }).config;

  layout = cfg: (eval cfg).services.xserver.xkb.layout;
  options = cfg: (eval cfg).services.xserver.xkb.options;
  keyMap = cfg: (eval cfg).console.keyMap;

  failures = lib.runTests {
    testEnableOnly = {
      expr =
        let
          config = eval { i18n.abnt2ext.enable = true; };
        in
        {
          inherit (config.services.xserver.xkb) layout;
          inherit (config.console) keyMap;
          inherit (config.services.xserver.xkb.extraLayouts.abnt2ext) languages;
        };
      expected = {
        layout = "us";
        keyMap = "us";
        languages = [ "por" ];
      };
    };

    testDefaultLayout = {
      expr =
        let
          config = eval {
            i18n.abnt2ext.enable = true;
            i18n.abnt2ext.defaultLayout = true;
          };
        in
        {
          inherit (config.services.xserver.xkb) layout options;
          inherit (config.console) keyMap;
        };
      expected = {
        layout = "abnt2ext";
        options = "terminate:ctrl_alt_bksp";
        keyMap = consoleMap;
      };
    };

    testConsoleOnly = {
      expr =
        let
          config = eval {
            i18n.abnt2ext.enable = true;
            i18n.abnt2ext.console.enable = true;
          };
        in
        {
          inherit (config.services.xserver.xkb) layout;
          inherit (config.console) keyMap;
        };
      expected = {
        layout = "us";
        keyMap = consoleMap;
      };
    };

    testConsoleOff = {
      expr =
        let
          config = eval {
            i18n.abnt2ext.enable = true;
            i18n.abnt2ext.defaultLayout = true;
            i18n.abnt2ext.console.enable = false;
          };
        in
        {
          inherit (config.services.xserver.xkb) layout;
          inherit (config.console) keyMap;
        };
      expected = {
        layout = "abnt2ext";
        keyMap = "us";
      };
    };

    testExplicitLayout = {
      expr = layout {
        i18n.abnt2ext.enable = true;
        i18n.abnt2ext.defaultLayout = true;
        services.xserver.xkb.layout = "abnt2ext,us";
      };
      expected = "abnt2ext,us";
    };

    testExplicitKeyMap = {
      expr = keyMap {
        i18n.abnt2ext.enable = true;
        i18n.abnt2ext.defaultLayout = true;
        console.keyMap = "br-abnt2";
      };
      expected = "br-abnt2";
    };

  };
in
pkgs.runCommand "abnt2ext-nixos-module-tests" { } (
  if failures == [ ] then
    "touch $out"
  else
    throw "failed tests: ${lib.generators.toPretty { } failures}"
)
