{
  description = "Read QR codes, Data Matrix and barcodes from images on the command line (qrscan)";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

  outputs =
    { self, nixpkgs }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
    in
    {
      packages = nixpkgs.lib.genAttrs systems (
        system:
        let
          packages = import ./default.nix { pkgs = nixpkgs.legacyPackages.${system}; };
        in
        packages // { default = packages.qrcode-barcode-scanner; }
      );
    };
}
