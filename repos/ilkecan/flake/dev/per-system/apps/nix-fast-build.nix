{
  ...
}:

let
  flakeModules = (import ../../../../modules).flake;
in
{
  imports = [
    flakeModules.nix-fast-build
  ];

  perSystem.nix-fast-build.args = {
    cachix-cache = "ilkecan";
    option = {
      extra-substituters = [
        "https://ilkecan.cachix.org?priority=41"
        "https://nix-community.cachix.org?priority=42"
      ];
      extra-trusted-public-keys = [
        "ilkecan.cachix.org-1:hXb7Vo9EzaXiEb0elvG6Tt5TrP3zrcadyoX8c+lbeCY="
        "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
      ];
    };
    skip-cached = true;
  };
}
