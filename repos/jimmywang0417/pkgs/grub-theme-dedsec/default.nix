let
  variants = import ./variants.nix;
in
{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  background ? variants.background.default,
  resolution ? variants.resolution.default,
  iconStyle ? variants.iconStyle.default,
}:
let
  selected = { inherit background resolution iconStyle; };
in
assert lib.all lib.id (
  lib.mapAttrsToList (
    name:
    { values, ... }:
    let
      choices = lib.concatStringsSep ", " values;
    in
    lib.assertMsg (builtins.elem selected.${name} values) "DedSec ${name} must be one of ${choices}"
  ) variants
);
stdenvNoCC.mkDerivation {
  pname = "grub-theme-dedsec";
  version = "0-unstable-2025-10-24";

  src = fetchFromGitHub {
    owner = "VandalByte";
    repo = "dedsec-grub2-theme";
    rev = "bbfe078386545688727f44897a7fede8af2c6dda";
    hash = "sha256-Q84+WZLO6C8jiphuwBxeECy5OM2+c3ZJCZ+8v0546EM=";
  };

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/icons"
    cp assets/backgrounds/${background}-${resolution}.png "$out/background.png"
    cp -r assets/icons-${resolution}/${iconStyle}/. "$out/icons/"
    cp -r assets/fonts/${resolution}/. "$out/"
    cp -r base/${resolution}/. "$out/"
    runHook postInstall
  '';

  meta = {
    description = "DedSec GRUB theme (${background}, ${resolution}, ${iconStyle} icons)";
    homepage = "https://github.com/VandalByte/dedsec-grub2-theme";
    license = lib.licenses.gpl3Only;
    platforms = lib.platforms.all;
  };
}
