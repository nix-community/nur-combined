{
  inputs,
  stdenv,
  enableGuestWaypipe ? false,
}:

let
  system = stdenv.hostPlatform.system;
  packages = inputs.wawona.packages.${system} or null;
  withoutReference =
    text: reference: replacement:
    let
      context = builtins.getContext text;
      removedContexts = builtins.attrNames (builtins.getContext reference);
      retainedContext = builtins.removeAttrs context removedContexts;
      replaced = builtins.replaceStrings [ reference ] [ replacement ] text;
    in
    builtins.appendContext (builtins.unsafeDiscardStringContext replaced) retainedContext;
  replaceReference =
    text: from: to:
    let
      replaced = builtins.replaceStrings [ from.outPath ] [ to.outPath ] text;
      removedContexts = builtins.attrNames (builtins.getContext from.outPath);
      retainedContext = builtins.removeAttrs (builtins.getContext text) removedContexts;
    in
    builtins.appendContext (builtins.unsafeDiscardStringContext replaced) (
      retainedContext // builtins.getContext to.outPath
    );
  upstreamApp = packages.wawona-macos;
  linuxWaypipe = inputs.wawona.packages.aarch64-linux.waypipe;
  appWithoutLinuxWaypipe = upstreamApp.overrideAttrs (old: {
    WAWONA_ALLOW_STALE_CALVER = "1";
    # Keep container VM support but omit the Linux guest Waypipe desktop bridge.
    installPhase = withoutReference old.installPhase linuxWaypipe.outPath "/dev/null";
  });
in
if packages == null then
  null
else if !stdenv.hostPlatform.isDarwin || enableGuestWaypipe then
  packages.wawona
else
  packages.wawona.overrideAttrs (old: {
    text = replaceReference old.text upstreamApp appWithoutLinuxWaypipe;
  })
