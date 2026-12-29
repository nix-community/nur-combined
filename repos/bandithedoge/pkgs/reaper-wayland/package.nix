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

  meta = old.meta // {
    maintainers = [ lib.maintainers.bandithedoge ];
  };
})
