{
  lib,
  buildGoModule,
  fetchFromGitHub,
  installShellFiles,
  coreutils,
  lld,
  nix-update-script,
  nixosTests,
  withCGO ? false,
}:
let
  version = "1.14.10";
in
import ./common.nix {
  inherit
    lib
    buildGoModule
    installShellFiles
    coreutils
    lld
    nix-update-script
    nixosTests
    version
    withCGO
    ;

  pname = "sing-box";
  homepage = "https://sing-box.sagernet.org";
  src = fetchFromGitHub {
    owner = "SagerNet";
    repo = "sing-box";
    tag = "v${version}";
    hash = "sha256-4o0TyKvWvWUemtue4zj5fPYaBIEOINosQoa96U3mREE=";
  };
  vendorHash = "sha256-m75QKJWYsIJxxUIShwAnDXHu2NDW2SURQUBQjvR0GJo=";
  updateExtraArgs = [
    "--override-filename"
    "pkgs/sing-box/stable.nix"
  ];
}
