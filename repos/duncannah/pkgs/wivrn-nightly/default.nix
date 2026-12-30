{ pkgs, nixpkgs-xr }:

let
  xrPkgs = pkgs.extend nixpkgs-xr.overlays.default;
in
xrPkgs.wivrn.overrideAttrs (previousAttrs: {
  pname = "wivrn-nightly-patched";

  postPatch = (previousAttrs.postPatch or "") + ''
    substituteInPlace dashboard/adb.cpp \
      --replace-fail '"wait-for-usb-device"' '"wait-for-any-device"'
  '';

  passthru = removeAttrs (previousAttrs.passthru or { }) [ "updateScript" ];

  meta = previousAttrs.meta // {
    description = "WiVRn nightly with my own patches";
    broken = (previousAttrs.meta.broken or false) || !pkgs.stdenv.hostPlatform.isLinux;
  };
})
