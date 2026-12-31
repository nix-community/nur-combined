{
  lib,
  stdenvNoCC,
  source,
}:
stdenvNoCC.mkDerivation {
  pname = "catppuccin-atuin";
  version = "0-unstable-${source.date}";

  inherit (source) src;

  installPhase = ''
    runHook preInstall
    cp -r themes/mocha "$out"
    runHook postInstall
  '';

  meta = {
    description = "Catppuccin Mocha theme for atuin";
    homepage = "https://github.com/catppuccin/atuin";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [attila];
    platforms = lib.platforms.all;
    sourceProvenance = [lib.sourceTypes.fromSource];
  };
}
