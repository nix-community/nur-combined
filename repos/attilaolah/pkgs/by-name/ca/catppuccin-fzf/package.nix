{
  lib,
  stdenvNoCC,
  source,
}:
stdenvNoCC.mkDerivation {
  pname = "catppuccin-fzf";
  version = "0-unstable-${source.date}";

  inherit (source) src;

  installPhase = ''
    runHook preInstall
    cp -r themes/catppuccin-fzf-mocha.fish "$out"
    runHook postInstall
  '';

  meta = {
    description = "Catppuccin Mocha theme for fzf";
    homepage = "https://github.com/catppuccin/fzf";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [attila];
    platforms = lib.platforms.all;
    sourceProvenance = [lib.sourceTypes.fromSource];
  };
}
