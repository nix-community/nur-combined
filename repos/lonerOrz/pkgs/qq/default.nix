{
  lib,
  stdenv,
  fetchurl,
  undmg,
  dpkg,
  autoPatchelfHook,
  makeShellWrapper,
  wrapGAppsHook3,
  writeShellApplication,
  jq,
  coreutils,
  gnused,

  alsa-lib,
  at-spi2-core,
  cups,
  glib,
  gtk3,
  libdrm,
  libgbm,
  libgcrypt,
  libGL,
  libkrb5,
  libnotify,
  libpulseaudio,
  libsecret,
  libssh2,
  libuuid,
  libxdamage,
  libayatana-appindicator,
  nettle,
  nettle_3 ? nettle,
  nss,
  systemdLibs,
  xdg-utils,

  commandLineArgs ? "",
  disableAutoUpdate ? true,
}@args:

let
  fetchqq =
    url: hash:
    fetchurl {
      inherit url hash;
      nativeBuildInputs = [ jq ];
      netrcPhase = ''
        touch netrc
        urls=("$(bash ${./sign-url.sh} "$url")")
      '';
    };

  passthru = finalAttrs: {
    sources = lib.importJSON ./sources.json;
    source =
      finalAttrs.passthru.sources.${stdenv.hostPlatform.system}
        or (throw "Unsupported system: ${stdenv.hostPlatform.system}");
    src = fetchqq finalAttrs.passthru.source.src.url finalAttrs.passthru.source.src.hash;
    updateScript = ./update.sh;
  };

  meta =
    finalAttrs:
    {
      homepage = "https://im.qq.com/index/";
      description = "Messaging app";
      platforms = lib.attrNames finalAttrs.passthru.sources;
      license = lib.licenses.unfree;
      sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
      maintainers = with lib.maintainers; [ lonerOrz ];
    }
    // lib.optionalAttrs stdenv.hostPlatform.isLinux {
      mainProgram = "qq";
    };

  args' = args // {
    pname = "qq";
    inherit
      commandLineArgs
      disableAutoUpdate
      nettle_3
      passthru
      meta
      ;
  };
in
if stdenv.hostPlatform.isDarwin then import ./darwin.nix args' else import ./linux.nix args'
