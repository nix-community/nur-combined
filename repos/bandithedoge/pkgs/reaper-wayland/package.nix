{
  lib,
  reaper,
  swell-wayland,
}:
reaper.overrideAttrs (old: {
  pname = "reaper-wayland";

  postInstall = ''
    cp ${swell-wayland}/lib/libSwell.so $out/opt/REAPER
  '';

  passthru = (old.passthru or { }) // {
    updateScript = null;
  };

  meta = old.meta // {
    maintainers = [ lib.maintainers.bandithedoge ];
  };
})
