{
  lib,
  stdenv,
  undmg,
  dpkg,
  autoPatchelfHook,
  makeShellWrapper,
  wrapGAppsHook3,
  writeShellScript,
  curl,
  cacert,
  jq,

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
  libssh2,
  libuuid,
  libxdamage,
  libayatana-appindicator,
  nss,
  systemdLibs,

  commandLineArgs ? "",
  disableAutoUpdate ? true,
}:

let
  sources = import ./sources.nix { fetchurl = x: x; };
  source =
    sources.${stdenv.hostPlatform.system}
      or (throw "Unsupported system: ${stdenv.hostPlatform.system}");

  pname = "qq";
  inherit (source) version;

  # The CDN sign-gates downloads; sign-url.sh mints a short-lived URL. The hash
  # is of the content bytes, so it stays stable across signatures.
  src = stdenv.mkDerivation {
    name = baseNameOf source.src.url;
    nativeBuildInputs = [
      curl
      cacert
      jq
    ];
    outputHashAlgo = "sha256";
    outputHash = lib.removePrefix "sha256-" source.src.hash;
    outputHashMode = "flat";

    URL = source.src.url;
    CURL_CA_BUNDLE = "${cacert}/etc/ssl/certs/ca-bundle.crt";
    SSL_CERT_FILE = "${cacert}/etc/ssl/certs/ca-bundle.crt";

    buildCommand = ''
      set -euo pipefail
      SIGNED="$(bash ${./sign-url.sh} "$URL")"
      if [ -z "$SIGNED" ]; then
        SIGNED="$URL"
      fi
      curl -fSL --retry 3 "$SIGNED" -o "$out"
    '';
  };

  # Pin the in-app version so QQ's updater cannot replace the patched binary.
  versionConfigScript = writeShellScript "qq-version-config.sh" ''
    set -euo pipefail

    if [[ -z "''${INTERNAL_VERSION:-}" ]]; then
      echo "INTERNAL_VERSION is not set, skipping version config management"
      exit 0
    fi

    CONFIG_PATH="''${XDG_CONFIG_HOME:-$HOME/.config}/QQ/versions/config.json"
    CONFIG_DIR="$(dirname "$CONFIG_PATH")"

    if [[ ! -f "$CONFIG_PATH" ]]; then
      mkdir -p "$CONFIG_DIR"
    else
      baseVersion=$(sed -n 's/.*"baseVersion"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$CONFIG_PATH")
      currentVersion=$(sed -n 's/.*"curVersion"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$CONFIG_PATH")

      if [[ "$baseVersion" == "$INTERNAL_VERSION" && "$currentVersion" == "$INTERNAL_VERSION" ]]; then
        echo "Version config file already up to date"
        if [[ -w "$CONFIG_PATH" ]]; then
          chmod u-w "$CONFIG_PATH"
        fi
        exit 0
      fi

      if [[ ! -w "$CONFIG_PATH" ]]; then
        chmod u+w "$CONFIG_PATH"
      fi
    fi

    cat > "$CONFIG_PATH" <<EOF
    {
      "_comment": "Managed by the Nix package to disable in-app auto updates; do not edit. Set disableAutoUpdate = false to opt out.",
      "baseVersion": "$INTERNAL_VERSION",
      "curVersion": "$INTERNAL_VERSION",
      "buildId": "''${INTERNAL_VERSION##*-}"
    }
    EOF

    chmod u-w "$CONFIG_PATH"
  '';

  passthru = {
    updateScript = ./update.sh;
  };

  meta = {
    homepage = "https://im.qq.com/index/";
    description = "Messaging app";
    platforms = [
      "aarch64-darwin"
      "aarch64-linux"
      "x86_64-darwin"
      "x86_64-linux"
    ];
    license = lib.licenses.unfree;
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    maintainers = with lib.maintainers; [ lonerOrz ];
    mainProgram = "qq";
  };
in

if stdenv.hostPlatform.isDarwin then
  stdenv.mkDerivation {
    inherit
      pname
      version
      src
      passthru
      meta
      ;

    nativeBuildInputs = [ undmg ];
    sourceRoot = ".";

    installPhase = ''
      runHook preInstall
      mkdir -p $out/Applications
      cp -a QQ.app $out/Applications
      runHook postInstall
    '';
  }

else
  stdenv.mkDerivation {
    inherit
      pname
      version
      src
      passthru
      meta
      ;

    nativeBuildInputs = [
      autoPatchelfHook
      makeShellWrapper
      wrapGAppsHook3
      dpkg
    ];

    buildInputs = [
      alsa-lib
      at-spi2-core
      cups
      glib
      gtk3
      libdrm
      libgbm
      libgcrypt
      libkrb5
      libpulseaudio
      nss
      libxdamage
      libssh2
    ];

    dontWrapGApps = true;

    runtimeDependencies = map lib.getLib [
      systemdLibs
      libkrb5
    ];

    installPhase = ''
      runHook preInstall

      mkdir -p $out/bin
      cp -r opt $out/opt
      cp -r usr/share $out/share

      # Remove bundled libssh2 copies that conflict with the system one.
      rm -f $out/opt/QQ/resources/app/libssh2.so.1
      rm -f $out/opt/QQ/resources/app/avsdk/bugly/libssh2.so.1

      substituteInPlace $out/share/applications/qq.desktop \
        --replace-fail "/opt/QQ/qq" "$out/bin/qq" \
        --replace-fail "/usr/share" "$out/share"

      makeShellWrapper $out/opt/QQ/qq $out/bin/qq \
        --prefix XDG_DATA_DIRS : "$GSETTINGS_SCHEMAS_PATH" \
        --prefix LD_LIBRARY_PATH : "$out/opt/QQ/resources/app/sharp-lib" \
        --prefix LD_PRELOAD : "${lib.makeLibraryPath [ libssh2 ]}/libssh2.so.1" \
        --prefix LD_LIBRARY_PATH : "${
          lib.makeLibraryPath [
            libGL
            libuuid
          ]
        }" \
        --add-flags "\''${NIXOS_OZONE_WL:+\''${WAYLAND_DISPLAY:+--ozone-platform-hint=auto --enable-features=WaylandWindowDecorations --enable-wayland-ime=true --wayland-text-input-version=3}}" \
        ${
          lib.optionalString (commandLineArgs != "") "--add-flags ${lib.escapeShellArg commandLineArgs}"
        } \
        "''${gappsWrapperArgs[@]}" \
        ${lib.optionalString disableAutoUpdate ''
          --set INTERNAL_VERSION "$(sed -n 's/.*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' $out/opt/QQ/resources/app/package.json)" \
          --run '${versionConfigScript} || true'
        ''}

      ln -s ${lib.getLib libayatana-appindicator}/lib/libayatana-appindicator3.so.1 \
        $out/opt/QQ/libappindicator3.so
      ln -s ${lib.getLib libnotify}/lib/libnotify.so.4 \
        $out/opt/QQ/libnotify.so

      runHook postInstall
    '';
  }
