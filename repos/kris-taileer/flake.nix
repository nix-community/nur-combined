{
  description = "unpaxer with extraction recipes";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/a349d4b3ce421fa2a68b233bf13609665ebf0884";

  outputs =
    { self, nixpkgs }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-darwin"
      ];
      eachSystem = nixpkgs.lib.genAttrs systems;
    in
    {
      packages = eachSystem (
        system:
        let
          pkgs = import nixpkgs { inherit system; };
          unpaxer = pkgs.callPackage ./packaging/nix/unpaxer.nix {
            src = self;
            version = (builtins.fromTOML (builtins.readFile ./Cargo.toml)).package.version;
            cargoHash = "sha256-zzWUxAcC446uOK3XXSpdMDHH5NfNX07GepXdlP6R71Q=";
          };
        in
        {
          inherit unpaxer;
          default = unpaxer;
          unpaxer-bridge = pkgs.callPackage ./packaging/nix/bridge.nix {
            inherit unpaxer;
            src = self;
            version = (builtins.fromTOML (builtins.readFile ./Cargo.toml)).package.version;
          };
        }
      );

      checks = eachSystem (system: {
        inherit (self.packages.${system}) unpaxer unpaxer-bridge;
      });

      devShells = eachSystem (
        system:
        let
          pkgs = import nixpkgs { inherit system; };
        in
        {
          default = pkgs.mkShell {
            UNPAXER_OCR_FONT = "${pkgs.dejavu_fonts}/share/fonts/truetype/DejaVuSansMono-Bold.ttf";
            nativeBuildInputs = [
              pkgs.cargo
              pkgs.rustc
              pkgs.go
              pkgs.pkg-config
              pkgs.binwalk
              (pkgs.python3.withPackages (ps: [
                ps.numpy
                ps.pillow
              ]))
              (pkgs.tesseract5.override { enableLanguages = [ "eng" ]; })
            ];
            buildInputs = [
              pkgs.libarchive
              pkgs.libjpeg_turbo
              pkgs.xz
              pkgs.zstd
            ];
          };
        }
      );
    };
}
