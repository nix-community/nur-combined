{
  lib,
  stdenvNoCC,
  fetchurl,
  unzip,
}:
stdenvNoCC.mkDerivation {
  pname = "aptos-fonts";
  # The version in the name table of the fonts.
  version = "2.01";

  src = fetchurl {
    name = "aptos-fonts.zip";
    url = "https://download.microsoft.com/download/8/6/0/860a94fa-7feb-44ef-ac79-c072d9113d69/Microsoft%20Aptos%20Fonts.zip";
    hash = "sha256-ZSj9Eg5xmp+YXpQhTspoh9FlO4hFaRankqYwsC6VsCU=";
  };

  sourceRoot = ".";

  nativeBuildInputs = [ unzip ];

  installPhase = ''
    runHook preInstall

    install -Dm444 -t $out/share/fonts/truetype *.ttf
    install -Dm444 "Microsoft Aptos Fonts EULA.rtf" $out/share/licenses/aptos-fonts/LICENSE.rtf

    runHook postInstall
  '';

  dontFixup = true;

  outputHashMode = "recursive";
  outputHash = "sha256-QVhbEwZa4ov6x+2EFedIGSqh3cROSSGhoXeAd3LLc9s=";

  # The license forbids redistribution. Keep the fonts out of binary caches: ci.nix does not cache
  # local builds.
  preferLocalBuild = true;

  meta = {
    description = "Microsoft's Aptos font family, the default in Microsoft Office";
    homepage = "https://www.microsoft.com/en-us/download/details.aspx?id=106087";
    license = lib.licenses.unfree;
    maintainers = [ lib.maintainers.kugland ];
    platforms = lib.platforms.all;
  };
}
