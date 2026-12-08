{
  rygt,
  gt7ps4,
}:

rygt.overrideAttrs (old: {
  pname = "rygt7";
  patches = (old.patches or [ ]) ++ [ ./gt7-ps4-default.patch ];

  meta = old.meta // {
    description = "RyGT executable porter configured for Gran Turismo 7 on PS4";
  };

  postInstall = (old.postInstall or "") + ''
    mkdir -p "$out/share/rygt7"
    ln -s ${gt7ps4} "$out/share/rygt7/gt7ps4"
  '';

  passthru = (old.passthru or { }) // {
    inherit gt7ps4;
  };
})
