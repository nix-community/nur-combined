{ ... }:
{
  sane.programs.tumiki-fighters = {
    buildCost = 1;
    sandbox.whitelistAudio = true;
    sandbox.whitelistDri = true; # not strictly necessary, but triples CPU perf
    sandbox.whitelistWayland = true;
    sandbox.whitelistX = true;
    sandbox.mesaCacheDir = ".cache/tumiki-fighters/mesa"; # TODO: is this the correct app-id?
    suggestedPrograms = [
      "xwayland" # XXX(2024-11-10): does not start without X(wayland), not even with SDL_VIDEDRIVER=wayland
    ];
  };
}
