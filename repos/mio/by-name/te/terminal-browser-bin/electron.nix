{
  lib,
  stdenv,
  fetchurl,
  unzip,
  makeWrapper,
  glib,
  gtk3,
  gtk4,
  wrapGAppsHook3,
  at-spi2-atk,
  libdrm,
  libgbm,
  libxkbcommon,
  libxshmfence,
  libGL,
  vulkan-loader,
  alsa-lib,
  cairo,
  cups,
  dbus,
  expat,
  gdk-pixbuf,
  nss,
  nspr,
  libxrandr,
  libxfixes,
  libxext,
  libxdamage,
  libxcomposite,
  libx11,
  libxkbfile,
  libxcb,
  pango,
  systemd,
  pciutils,
  libnotify,
  pipewire,
  libsecret,
  libpulseaudio,
  speechd-minimal,
}:

let
  version = "45.5.0";
  sources = {
    x86_64-linux = {
      tag = "linux-x64";
      hash = "sha256-zCk+gO86qw/HNM17sQFU/mpHfChVOl3iM77CGfouL5g=";
    };
    aarch64-linux = {
      tag = "linux-arm64";
      hash = "sha256-BY1f8Gr/fIuYYuoxrvJbBriZYAOy28Nt7UsldNI/1fQ=";
    };
    x86_64-darwin = {
      tag = "darwin-x64";
      hash = "sha256-+Zm+UvoJ1GrqUw2MyE0oaAUvgX7u/U2GWZTf6e2gcCk=";
    };
    aarch64-darwin = {
      tag = "darwin-arm64";
      hash = "sha256-8qlSChsWIrm2EOEcVKlkjFsd5yepFiX/rqi4s8BvD+A=";
    };
  };
  source =
    sources.${stdenv.hostPlatform.system}
      or (throw "terminal-browser: unsupported Electron platform ${stdenv.hostPlatform.system}");

  src = fetchurl {
    url = "https://github.com/zenbu-labs/terminal-browser/releases/download/electron-v${version}/electron-v${version}-${source.tag}.zip";
    inherit (source) hash;
  };

in
stdenv.mkDerivation (finalAttrs: {
  pname = "electron-terminal-browser";
  inherit version src;

  nativeBuildInputs = [
    unzip
    makeWrapper
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [
    wrapGAppsHook3
  ];

  buildInputs = lib.optionals stdenv.hostPlatform.isLinux [
    glib
    gtk3
    gtk4
  ];

  dontUnpack = true;
  dontConfigure = true;
  dontBuild = true;
  dontWrapGApps = true;

  installPhase = ''
    runHook preInstall

    ${
      if stdenv.hostPlatform.isDarwin then
        ''
          mkdir -p $out/Applications $out/bin
          unzip $src
          mv Electron.app $out/Applications
          makeWrapper $out/Applications/Electron.app/Contents/MacOS/pixel $out/bin/electron
        ''
      else
        ''
          mkdir -p $out/libexec/electron
          unzip -d $out/libexec/electron $src
          chmod u-x $out/libexec/electron/*.so*
        ''
    }

    runHook postInstall
  '';

  preFixup = lib.optionalString stdenv.hostPlatform.isLinux ''
    makeWrapper "$out/libexec/electron/pixel" $out/bin/electron \
      "''${gappsWrapperArgs[@]}"
  '';

  postFixup = lib.optionalString stdenv.hostPlatform.isLinux ''
    patchelf \
      --set-interpreter "$(cat $NIX_CC/nix-support/dynamic-linker)" \
      --set-rpath "${
        lib.makeLibraryPath [
          alsa-lib
          at-spi2-atk
          cairo
          cups
          dbus
          expat
          gdk-pixbuf
          glib
          gtk3
          gtk4
          nss
          nspr
          libx11
          libxcb
          libxcomposite
          libxdamage
          libxext
          libxfixes
          libxrandr
          libxkbfile
          pango
          pciutils
          stdenv.cc.cc
          systemd
          libnotify
          pipewire
          libsecret
          libpulseaudio
          speechd-minimal
          libdrm
          libgbm
          libxkbcommon
          libxshmfence
          libGL
          vulkan-loader
        ]
      }:$out/libexec/electron" \
      $out/libexec/electron/pixel \
      $out/libexec/electron/chrome_crashpad_handler

    rm "$out/libexec/electron/libvulkan.so.1"
    ln -s -t "$out/libexec/electron" "${lib.getLib vulkan-loader}/lib/libvulkan.so.1"
  '';

  passthru = {
    executable =
      if stdenv.hostPlatform.isDarwin then
        "${finalAttrs.finalPackage}/Applications/Electron.app/Contents/MacOS/pixel"
      else
        "${finalAttrs.finalPackage}/libexec/electron/pixel";
    dist =
      finalAttrs.finalPackage
      + (if stdenv.hostPlatform.isDarwin then "/Applications" else "/libexec/electron");
  };

  meta = {
    description = "Patched Electron runtime for terminal-browser";
    homepage = "https://github.com/zenbu-labs/terminal-browser";
    license = lib.licenses.mit;
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
      "x86_64-darwin"
      "aarch64-darwin"
    ];
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    mainProgram = "electron";
  };
})
