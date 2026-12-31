{
  lib,
  stdenvNoCC,
  source,
}:
stdenvNoCC.mkDerivation {
  pname = "catppuccin-foot";
  version = "0-unstable-${source.date}";

  inherit (source) src;

  installPhase = ''
    runHook preInstall
    cp -r themes/catppuccin-mocha.ini "$out"
    runHook postInstall
  '';

  meta = {
    description = "Catppuccin Mocha theme for foot";
    homepage = "https://github.com/catppuccin/foot";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [attila];
    platforms = lib.platforms.all;
    sourceProvenance = [lib.sourceTypes.fromSource];
  };
}
