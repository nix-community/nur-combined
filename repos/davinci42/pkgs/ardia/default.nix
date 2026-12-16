{
  lib,
  stdenvNoCC,
  fetchGithubRelease,
  addDriverRunpath,
  bintools,
  makeWrapper,
  patchelf,
  unzip,
  # Runtime libraries
  adwaita-icon-theme,
  alsa-lib,
  at-spi2-atk,
  at-spi2-core,
  atk,
  cairo,
  cups,
  curl,
  dbus,
  expat,
  fontconfig,
  freetype,
  gcc-unwrapped,
  gdk-pixbuf,
  glib,
  gsettings-desktop-schemas,
  gtk3,
  gtk4,
  harfbuzz,
  hicolor-icon-theme,
  libdrm,
  liberation_ttf,
  libexif,
  libgbm,
  libglvnd,
  libkrb5,
  libpulseaudio,
  libsecret,
  libva,
  libx11,
  libxcb,
  libxcomposite,
  libxcursor,
  libxdamage,
  libxext,
  libxfixes,
  libxi,
  libxkbcommon,
  libxrandr,
  libxrender,
  libxscrnsaver,
  libxshmfence,
  libxtst,
  nspr,
  nss,
  openssl,
  pango,
  pciutils,
  pipewire,
  snappy,
  speechd-minimal,
  systemdLibs,
  vulkan-loader,
  wayland,
  zlib,
  # Launcher / runtime tools
  bash,
  coreutils,
  gnugrep,
  util-linux,
  xdg-utils,
  # Optional features
  commandLineArgs ? "",
  pulseSupport ? true,
  libvaSupport ? true,
}:
let
  inherit (stdenvNoCC.hostPlatform) isDarwin isLinux;

  deps = [
    alsa-lib
    at-spi2-atk
    at-spi2-core
    atk
    cairo
    cups
    curl
    dbus
    expat
    fontconfig
    freetype
    gcc-unwrapped.lib
    gdk-pixbuf
    glib
    gtk3
    gtk4
    harfbuzz
    libdrm
    liberation_ttf
    libexif
    libgbm
    libglvnd
    libkrb5
    libsecret
    libx11
    libxcb
    libxcomposite
    libxcursor
    libxdamage
    libxext
    libxfixes
    libxi
    libxkbcommon
    libxrandr
    libxrender
    libxscrnsaver
    libxshmfence
    libxtst
    nspr
    nss
    openssl
    pango
    pciutils
    pipewire
    snappy
    speechd-minimal
    systemdLibs
    vulkan-loader
    wayland
    zlib
  ]
  ++ lib.optional pulseSupport libpulseaudio
  ++ lib.optional libvaSupport libva;

  rpath =
    lib.makeLibraryPath deps
    + ":"
    + lib.makeSearchPathOutput "lib" "lib64" deps
    + ":${addDriverRunpath.driverLink}/lib";

  binpath = lib.makeBinPath [
    bash
    coreutils
    gnugrep
    util-linux
  ];
in
stdenvNoCC.mkDerivation (
  finalAttrs:
  let
    release = fetchGithubRelease {
      owner = "ardia-browser";
      repo = "ardia";
      tag = "v${finalAttrs.version}";
      attrPath = "ardia";
      extraUpdateArgs = [
        "--version-regex"
        "v([0-9]+\\.[0-9]+\\.[0-9]+)"
      ];
      assets = {
        x86_64-linux = {
          asset = "Ardia-${finalAttrs.version}-linux-x64.tar.xz";
          hash = "sha256-+mrvpR/2urPtmVXJZDXZU2diLowMl0ZnX54V+/dlikg=";
        };
        aarch64-darwin = {
          asset = "Ardia-${finalAttrs.version}.zip";
          hash = "sha256-V9HNVsoddGkMNAEJEB3quG86PjqVMmFmWo9Qaduz2Y8=";
        };
      };
    };
  in
  {
    pname = "ardia";
    version = "0.2.51";

    inherit (release) src passthru;

    strictDeps = false;

    nativeBuildInputs =
      lib.optionals isLinux [
        makeWrapper
        patchelf
      ]
      ++ lib.optionals isDarwin [ unzip ];

    buildInputs = lib.optionals isLinux [
      adwaita-icon-theme
      glib
      gsettings-desktop-schemas
      gtk3
      gtk4
      hicolor-icon-theme
    ];

    dontConfigure = true;
    dontBuild = true;
    dontStrip = true;
    dontFixup = isDarwin;

    installPhase =
      if isDarwin then
        ''
          runHook preInstall
          mkdir -p "$out/Applications/Ardia.app"
          cp -a . "$out/Applications/Ardia.app/"
          runHook postInstall
        ''
      else
        ''
          runHook preInstall

          mkdir -p "$out/bin" "$out/lib" "$out/share"
          cp -a lib/ardia "$out/lib/ardia"
          cp -a share/applications share/icons "$out/share/"

          rm "$out/lib/ardia/libvulkan.so.1"
          ln -s "${lib.getLib vulkan-loader}/lib/libvulkan.so.1" "$out/lib/ardia/libvulkan.so.1"

          for elf in "$out"/lib/ardia/{ardia,chrome-sandbox,chrome_crashpad_handler}; do
            patchelf --set-rpath "$out/lib/ardia:${rpath}" "$elf"
            patchelf --set-interpreter "${bintools.dynamicLinker}" "$elf"
          done

          for so in "$out"/lib/ardia/{libardia_app.so,libEGL.so,libGLESv2.so,libvk_swiftshader.so,libwayland-client.so.0}; do
            patchelf --set-rpath "$out/lib/ardia:${rpath}" "$so"
          done

          substituteInPlace "$out/lib/ardia/ardia-launch" \
            --replace-fail 'exec "$browser" "$@"' \
            'exec "$browser" ''${NIXOS_OZONE_WL:+''${WAYLAND_DISPLAY:+--ozone-platform-hint=auto --enable-features=WaylandWindowDecorations --enable-wayland-ime=true}} ${commandLineArgs} "$@"'

          for entry in "$out"/share/applications/ardia*.desktop; do
            substituteInPlace "$entry" \
              --replace-fail "Exec=ardia " "Exec=$out/bin/ardia "
          done

          makeWrapper "$out/lib/ardia/ardia-launch" "$out/bin/ardia" \
            --prefix LD_LIBRARY_PATH : "$out/lib/ardia:${rpath}" \
            --prefix PATH : "${binpath}" \
            --suffix PATH : "${lib.makeBinPath [ xdg-utils ]}" \
            --prefix XDG_DATA_DIRS : "$XDG_ICON_DIRS:$GSETTINGS_SCHEMAS_PATH:${addDriverRunpath.driverLink}/share"

          runHook postInstall
        '';

    doInstallCheck = true;
    installCheckPhase =
      if isDarwin then
        ''
          runHook preInstallCheck
          test -x "$out/Applications/Ardia.app/Contents/MacOS/Ardia"
          grep -qF "<string>${finalAttrs.version}</string>" "$out/Applications/Ardia.app/Contents/Info.plist"
          runHook postInstallCheck
        ''
      else
        ''
          runHook preInstallCheck
          test "$(cat "$out/lib/ardia/VERSION")" = "${finalAttrs.version}"
          test -x "$out/bin/ardia"
          grep -qF "Exec=$out/bin/ardia " "$out/share/applications/ardia.desktop"
          runHook postInstallCheck
        '';

    meta = {
      description = "Chromium-based browser with Arc's sidebar, Dia's polish, and built-in uBlock Origin";
      homepage = "https://ardia.dev";
      changelog = "https://github.com/ardia-browser/ardia/releases/tag/v${finalAttrs.version}";
      license = lib.licenses.gpl3Only;
      sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
      inherit (release) platforms;
    }
    // lib.optionalAttrs isLinux {
      mainProgram = "ardia";
    };
  }
)
