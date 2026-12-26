{
  lib,
  stdenvNoCC,
  requireFile,
  p7zip,
}:
stdenvNoCC.mkDerivation {
  pname = "adobe-font-folio";
  version = "11.0.0";

  src = requireFile {
    name = "adobe-font-folio-11";
    hashMode = "recursive";
    hash = "sha256-XY1tjP2OnP4wLxIn500vmlY+WNc8UAae8ZSKngbIK14=";
    message = ''
      Adobe Font Folio 11 is commercial software and cannot be downloaded
      automatically. If you have a license, put your disc image, named
      "Adobe Font Folio 11.iso", in a directory named adobe-font-folio-11,
      and add that directory to the Nix store:

        nix-store --add-fixed --recursive sha256 adobe-font-folio-11

      If the hash of your copy differs, override src and outputHash.
    '';
  };

  nativeBuildInputs = [ p7zip ];

  installPhase = ''
    runHook preInstall

    7z x "Adobe Font Folio 11.iso" -oiso_contents
    mkdir -p $out/share/fonts/{opentype,truetype}
    find iso_contents -type f -iname "*.otf" -exec cp {} $out/share/fonts/opentype/ \;
    find iso_contents -type f -iname "*.ttf" -exec cp {} $out/share/fonts/truetype/ \;
    chmod 0444 $out/share/fonts/opentype/* $out/share/fonts/truetype/*
    rm -rf iso_contents

    runHook postInstall
  '';

  outputHashMode = "recursive";
  outputHash = "sha256-t++xil6XBkzca9K0YfDcL45qTpLV+5AY95AlKpKr0hI=";

  # Keep the fonts out of binary caches: ci.nix does not cache local builds.
  preferLocalBuild = true;

  meta = {
    description = "Adobe Font Folio 11, a collection of OpenType fonts";
    homepage = "https://helpx.adobe.com/fonts/web/kb/font-folio-end-of-sale.html";
    license = lib.licenses.unfree;
    maintainers = [ lib.maintainers.kugland ];
    platforms = lib.platforms.all;
  };
}
