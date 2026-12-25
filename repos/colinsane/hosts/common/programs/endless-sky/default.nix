{ pkgs, ... }:
{
  sane.programs.endless-sky = {
    buildCost = 1;
    persist.byStore.plaintext = [ ".local/share/endless-sky" ];
    sandbox.mesaCacheDir = ".cache/endless-sky/mesa";
    sandbox.whitelistAudio = true;
    sandbox.whitelistDri = true;
    sandbox.whitelistWayland = true;
    packageUnwrapped = pkgs.endless-sky.overrideAttrs (base: {
      nativeBuildInputs = (base.nativeBuildInputs or [ ]) ++ [
        pkgs.makeWrapper
      ];
      postInstall = (base.postInstall or "") + ''
        wrapProgram $out/bin/endless-sky --set SDL_VIDEODRIVER wayland
      '';
    });
  };
}
