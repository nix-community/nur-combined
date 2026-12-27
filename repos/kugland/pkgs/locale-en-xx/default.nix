{
  lib,
  stdenvNoCC,
  fetchurl,
}:
# Only the source of the locale. The NixOS module of the same name compiles it
# into the system's locale archive.
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "locale-en-xx";
  version = "2017";

  src = fetchurl {
    url = "https://xyne.dev/projects/locale-en_xx/src/locale-en_xx-${finalAttrs.version}.tar.xz";
    hash = "sha256-tHnpczSat4jPuWe6G0Q12qouumXjlUMNb6rBKQvfIog=";
  };

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    install -Dm444 -t $out/share/i18n/locales en_XX@POSIX
    install -Dm444 -t $out/share/doc/locale-en-xx README CHANGELOG

    runHook postInstall
  '';

  meta = {
    description = "Mixed international English locale with ISO and POSIX formats";
    homepage = "https://xyne.dev/projects/locale-en_xx/";
    license = lib.licenses.gpl2Plus;
    maintainers = [ lib.maintainers.kugland ];
    platforms = lib.platforms.linux;
  };
})
