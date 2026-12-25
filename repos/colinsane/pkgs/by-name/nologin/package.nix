{
  linkBinIntoOwnPackage,
  shadow,
}:
(linkBinIntoOwnPackage shadow "nologin").overrideAttrs (prevAttrs: {
  passthru = (prevAttrs.passthru or { }) // {
    shellPath = "/bin/nologin";
  };
})
