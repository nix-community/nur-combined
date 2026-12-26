{
  lib,
  stdenvNoCC,
  fetchurl,
  p7zip,
}:
let
  # The URLs carry no version, so a hash stops matching when Apple updates that image. update.sh
  # refreshes this file, and .github/workflows/update-apple-fonts.yml runs it daily.
  sources = lib.importJSON ./sources.json;
in
stdenvNoCC.mkDerivation {
  pname = "apple-fonts";
  # The date of the newest image.
  inherit (sources) version;

  srcs = lib.mapAttrsToList (
    name: image:
    fetchurl {
      url = "https://devimages-cdn.apple.com/design/resources/download/${name}.dmg";
      inherit (image) hash;
    }
  ) sources.images;

  sourceRoot = ".";

  nativeBuildInputs = [ p7zip ];

  # Each image holds an installer package, whose payload is a cpio archive with the fonts. 7z opens
  # some images straight to the payload, and others only to the package.
  unpackCmd = ''
    dir=$(basename "$(stripHash "$curSrc")" .dmg)
    7z x "$curSrc" -o"$dir" >/dev/null
    if [ ! -e "$dir/Payload~" ]; then
      7z x "$dir"/*/*.pkg -o"$dir" >/dev/null
    fi
    7z x -tcpio "$dir/Payload~" -o"$dir" './Library/Fonts/*' >/dev/null
    rm "$dir/Payload~"
  '';

  installPhase = ''
    runHook preInstall

    for dir in ${toString (lib.attrNames sources.images)}; do
      fonts=("$dir"/Library/Fonts/*.[ot]tf)
      [ -e "''${fonts[0]}" ] || { echo "no fonts in $dir.dmg" >&2; exit 1; }
    done
    install -Dm444 -t $out/share/fonts/opentype */Library/Fonts/*.otf
    install -Dm444 -t $out/share/fonts/truetype */Library/Fonts/*.ttf

    runHook postInstall
  '';

  dontFixup = true;

  outputHashMode = "recursive";
  inherit (sources) outputHash;

  # The license forbids redistribution. Keep the fonts out of binary caches: ci.nix does not cache
  # local builds.
  preferLocalBuild = true;

  meta = {
    description = "Apple's San Francisco and New York font families";
    homepage = "https://developer.apple.com/fonts/";
    license = lib.licenses.unfree;
    maintainers = [ lib.maintainers.kugland ];
    platforms = lib.platforms.all;
  };
}
