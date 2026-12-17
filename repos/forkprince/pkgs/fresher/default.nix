{
  stdenvNoCC,
  fetchurl,
  _7zz,
  lib,
}: let
  ver = lib.helper.read ./version.json;
in
  stdenvNoCC.mkDerivation (lib.helper.mkDarwin {
    pname = "fresher";
    inherit (ver) version;

    src = fetchurl (lib.helper.getSingle ver);

    nativeBuildInputs = [_7zz];

    meta = {
      description = "Disk cleaner for macOS that finds what a developer's Mac piles up and removes only what you confirm";
      homepage = "https://getfresher.app/";
      maintainers = with lib.maintainers; [Prinky];
      license = with lib.licenses; [mit asl20];
    };
  })
