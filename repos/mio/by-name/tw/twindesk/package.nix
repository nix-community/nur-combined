{
  pkgs,
  fetchFromGitHub,
  nix-update,
  writeShellApplication,
}:
let
  version = "3.3.4";
  src = fetchFromGitHub {
    owner = "InukaAsith";
    repo = "TwinDesk";
    tag = "v${version}";
    hash = "sha256-EEbQkqSoCIi9R+LD+BlM4rSOqFZuHpIcTd4nCTlCU0I=";
  };

  # Reuse the release's Linux build, including its Rust helpers and dependency pins.
  # Supply this repository's nixpkgs so the upstream flake lock is not needed.
  upstream = (import "${src}/flake.nix").outputs {
    self = src.outPath;
    nixpkgs = {
      inherit (pkgs) lib;
      outPath = pkgs.path;
    };
  };
  system = pkgs.stdenv.hostPlatform.system;
  # Keep upstream's platform metadata accessible on unsupported systems.
  package = (upstream.packages.${system} or upstream.packages.x86_64-linux).twindesk;
in
package.overrideAttrs {
  inherit version src;
  passthru.updateScript = writeShellApplication {
    name = "update-twindesk";
    runtimeInputs = [ nix-update ];
    text = ''
      exec nix-update --flake --src-only \
        --version-regex '^v([0-9]+[.][0-9]+[.][0-9]+)$' \
        --override-filename by-name/tw/twindesk/package.nix twindesk "$@"
    '';
  };
}
