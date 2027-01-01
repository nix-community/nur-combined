{
  config,
  lib,
  pkgs,
  ...
}:

let
  # updated 2027-01-01 (v0.11.0 tag)
  blood-nix = builtins.getFlake "github:grisetio/blood-nix/099288efcd8903807f3d17ecc854bed8f050d4e5";
  bloodPkgs = blood-nix.packages.${pkgs.stdenv.hostPlatform.system};
in
{
  options.nagy.blood = {
    package = lib.mkOption {
      type = lib.types.package;
      default = bloodPkgs.blood;
      description = "Blood compiler package.";
    };

    treeSitterGrammar = lib.mkOption {
      type = lib.types.package;
      default = bloodPkgs.tree-sitter-blood;
      description = "Tree-sitter grammar for Blood.";
    };
  };

  config.nixpkgs.overlays = [
    (final: prev: {
      # Blood language support: https://github.com/XAMPPRocky/tokei/pull/1416
      # Adds .blood recognition; Emacs tokei embeds this patched binary.
      tokei =
        assert lib.assertMsg (prev.tokei.version == "15.0.0" && (prev.tokei.patches or [ ]) == [ ])
          "nixpkgs tokei changed (${prev.tokei.version}): check whether Blood support is included and drop the tokei patch in modules/blood.nix";
        prev.tokei.overrideAttrs (
          {
            patches ? [ ],
            ...
          }:
          {
            patches = patches ++ [
              (prev.fetchpatch {
                url = "https://github.com/XAMPPRocky/tokei/commit/514f982c284b226929f6f6364800f63fa984717b.patch";
                hash = "sha256-WpLH2BISz/WoUed7rhudtS2zaUjIuicDRvTetIxIxvw=";
              })
            ];
          }
        );
    })
  ];

  config.environment.systemPackages = [
    config.nagy.blood.package
  ];
}
