{
  rygt,
  gt7ps4,
}:

rygt.overrideAttrs (old: {
  pname = "rygt7";

  postInstall = (old.postInstall or "") + ''
    mkdir -p "$out/share/rygt7"
    ln -s ${gt7ps4} "$out/share/rygt7/gt7ps4"
  '';

  passthru = (old.passthru or { }) // {
    inherit gt7ps4;
  };
})
