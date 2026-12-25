{ pkgs, ... }:
{
  sane.programs.supertux = {
    buildCost = 1;
    sandbox.whitelistAudio = true;
    sandbox.whitelistDri = true;
    sandbox.whitelistWayland = true;
    # supertux.sandbox.whitelistX = true;
    sandbox.mesaCacheDir = ".cache/supertux2/mesa"; # TODO: is this the correct app-id?
    persist.byStore.plaintext = [ ".local/share/supertux2" ];
    packageUnwrapped = pkgs.supertux.overrideAttrs (base: {
      nativeBuildInputs = (base.nativeBuildInputs or [ ]) ++ [
        pkgs.makeWrapper
      ];
      postInstall = (base.postInstall or "") + ''
        wrapProgram $out/bin/supertux2 --set SDL_VIDEODRIVER wayland
      '';
    });
  };
}
