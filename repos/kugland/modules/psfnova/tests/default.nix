{ pkgs }:
let
  inherit (pkgs) lib;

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

  consoleFont = cfg: (eval cfg).console.font;
  fails = cfg: !(builtins.tryEval (consoleFont cfg)).success;

  custom = {
    console.psfnova = {
      enable = true;
      size = "16x32";
      preset = "cp850";
      charsets = [
        "iso-8859-7"
        "powerline"
      ];
      characters = [
        "≠"
        "U+FFFD"
        "Šš"
      ];
    };
  };

  failures = lib.runTests {
    testDisabled = {
      expr = consoleFont { };
      expected = null;
    };

    testEnabled = {
      expr =
        let
          config = eval { console.psfnova.enable = true; };
        in
        config.console.font == "${config.console.psfnova.font}";
      expected = true;
    };

    testExplicitFont = {
      expr = consoleFont {
        console.psfnova.enable = true;
        console.font = "Lat2-Terminus16";
      };
      expected = "Lat2-Terminus16";
    };

    testUnknownNames = {
      expr = map fails [
        {
          console.psfnova.enable = true;
          console.psfnova.preset = "iso-8859-1";
        }
        {
          console.psfnova.enable = true;
          console.psfnova.charsets = [ "pan_latin" ];
        }
      ];
      expected = [
        true
        true
      ];
    };
  };
in
{
  psfnova-module =
    pkgs.runCommand "psfnova-module-tests"
      {
        nativeBuildInputs = [ pkgs.kbd ];
        font = (eval custom).console.font;
        preset = "${
          pkgs.callPackage ../../../pkgs/psfnova { }
        }/share/consolefonts/psfnova-cp850-16x32.psfu";
      }
      (
        if failures == [ ] then
          ''
            psfgettable "$font" table
            psfgettable "$preset" preset-table

            # One of each charset, and all of the characters.
            for codepoint in 03b1 e0b0 2260 fffd 0160 0161; do
              grep -iq "U+$codepoint" table || { echo "U+$codepoint is missing"; exit 1; }
              if grep -iq "U+$codepoint" preset-table; then
                echo "U+$codepoint is already in the preset"
                exit 1
              fi
            done

            touch $out
          ''
        else
          throw "failed tests: ${lib.generators.toPretty { } failures}"
      );
}
