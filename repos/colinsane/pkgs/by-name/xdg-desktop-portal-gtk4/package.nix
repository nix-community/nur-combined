{
  callPackage,
  fetchFromGitHub,
  gitUpdater,
  lib,
}:
let
  version = "1.7.1";
  src = fetchFromGitHub {
    owner = "JohnRTitor";
    repo = "xdg-desktop-portal-gtk4";
    rev = "v${version}";
    hash = "sha256-c0LT2vv9bgZORVvPlWiPFMuDVvdOYOOJs0n+ir5v+ko=";
  };
  pkg = callPackage "${src}/packaging/nix/package.nix" { };
in
pkg.overrideAttrs (base: {
  inherit src version;
  # inherit version;
  # __intentionallyOverridingVersion = true;
  passthru = (base.passthru or { }) // {
    updateScript = gitUpdater {
      rev-prefix = "v";
    };
  };
  meta.platforms = lib.platforms.linux;
})
