# Manrope was removed from nixpkgs after 25.11; packaged here from the same upstream pin.
{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
}:
stdenvNoCC.mkDerivation {
  pname = "manrope";
  version = "4.505";

  src = fetchFromGitHub {
    owner = "sharanda";
    repo = "manrope";
    rev = "d79b66b10608610692d59f4107791d249d244416"; # The repository has no tags.
    hash = "sha256-dxnCOkPUEG0knSekolx2+SGJR81vRK0wUrbzGH4KGD0=";
  };

  dontConfigure = true;
  dontBuild = true;
  dontFixup = true;

  installPhase = ''
    runHook preInstall
    install -Dm644 fonts/otf/*.otf -t $out/share/fonts/opentype
    install -Dm644 fonts/ttf/*.ttf fonts/variable/*.ttf -t $out/share/fonts/truetype
    runHook postInstall
  '';

  meta = {
    description = "Open-source modern sans-serif font family";
    homepage = "https://www.gent.media/manrope";
    license = lib.licenses.ofl;
    platforms = lib.platforms.all;
  };
}
