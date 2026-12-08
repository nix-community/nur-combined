{
  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    flake-parts.follows = "baskingspot/flake-parts";
    baskingspot = {
      url = "github:baskingspot/nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    inputs@{ flake-parts, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];

      imports = with inputs.baskingspot.flakeModules; [
        (zig.fromBuildZon {
          file = ./build.zig.zon;
          fallback = "0.17";
        })
      ];

      perSystem =
        { pkgs, config, ... }:
        {
          formatter = pkgs.nixfmt-tree;

          devShells.default = pkgs.mkShell {
            inputsFrom = [ config.devShells.zig ];

            # Project-specific tools.
            packages = with pkgs; [ ];
          };
        };
    };
}
