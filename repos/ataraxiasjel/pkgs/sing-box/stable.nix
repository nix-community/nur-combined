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
  version = "1.14.6";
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
    hash = "sha256-ljSllUK2d2cbemUhvdokdC7ULIfWW8o0k076yJ0fedY=";
  };
  vendorHash = "sha256-Vsqy2G/HJ9Kzoek3yciJPoOqRyH0b24rWNxQXCnjuZw=";
  updateExtraArgs = [
    "--override-filename"
    "pkgs/sing-box/stable.nix"
  ];
}
