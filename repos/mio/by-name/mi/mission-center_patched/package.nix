{ mission-center }:

mission-center.overrideAttrs (old: {
  pname = "mission-center_patched";
  patches = (old.patches or [ ]) ++ [ ./lpcamm2-form-factor.patch ];
})
