{ lib
, rustPlatform
, rustc
, fetchFromGitHub
, pkg-config
, glib
, openssl
, postgresql
, stdenv
, darwin
, ostree-full
, aws-lc ? null
, cacert
}:

let
  # Oldest rustc that builds this release: std::fs::set_times is stable since
  # 1.99 (locked deps such as parking_lot need 1.95). Upstream declares no
  # rust-version, so raise this when an update needs a newer compiler.
  minRust = "1.99";
in
rustPlatform.buildRustPackage rec {
  pname = "flat-manager";
  version = "0.5.4";

  src = fetchFromGitHub {
    owner = "flatpak";
    repo = "flat-manager";
    rev = version;
    hash = "sha256-HF5ejPYZx2jcR32XKQUR56aVzxjaUaMY7kVMnmzq6Ts=";
  };

  cargoHash = "sha256-TwA6ZzOro7U36yTEYMM/1zPORQG7WayKeBs7/BJeg5o=";

  nativeBuildInputs = [
    pkg-config
  ];


  buildInputs = [
    glib
    openssl
    postgresql
    ostree-full
  ]
  # nixpkgs' cargo setup hook sets AWS_LC_SYS_USE_SYSTEM=1, so aws-lc-sys
  # (pulled in via rustls) needs the system library.
  ++ lib.optional (aws-lc != null) aws-lc
  ++ lib.optionals stdenv.isDarwin [
    darwin.apple_sdk.frameworks.Security
    darwin.apple_sdk.frameworks.SystemConfiguration
  ];

  nativeCheckInputs = [
    ostree-full # ostree tests run the `ostree` CLI
    cacert # webhook tests build an HTTPS client from the system CA store
  ];

  meta = {
    description = "Manager for flatpak repositories";
    homepage = "https://github.com/flatpak/flat-manager";
    license = with lib.licenses; [ asl20 mit ];
    maintainers =
      let m = lib.maintainers or {};
      in lib.optionals (m ? szanko) [ m.szanko ];
    mainProgram = "flat-manager";
    # Too old a toolchain in this nixpkgs (e.g. 25.11): ci.nix skips broken packages.
    broken = lib.versionOlder rustc.version minRust;
  };
}
