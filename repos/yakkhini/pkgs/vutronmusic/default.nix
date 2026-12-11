{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  makeShellWrapper,
  wrapGAppsHook3,
  dpkg,
  alsa-lib,
  fontconfig,
  libgcc,
  libxcb,
  libgbm,
  libxkbcommon,
  libxshmfence,
  libdrm,
  libGL,
  libnotify,
  libpulseaudio,
  libsecret,
  libuuid,
  libayatana-appindicator,
  nss,
  nspr,
  mesa,
  pciutils,
  pipewire,
  udev,
  util-linux,
  vulkan-loader,
  gtk3,
}: let
  pname = "vutronmusic";
  version = "4.2.0";

  srcs = {
    x86_64-linux = fetchurl {
      url = "https://github.com/stark81/VutronMusic/releases/download/v${version}/VutronMusic-${version}_linux_amd64.deb";
      hash = "sha256-EoC6cnvSFS+UfXabLdBwcVVIb4r36LV9IA9JpojHkjc=";
    };
    # aarch64-linux = fetchurl {
    #   url = "https://github.com/stark81/VutronMusic/releases/download/v${version}/yesplaymusic_${version'}_arm64.deb";
    #   hash = "sha256-PP0apybSORqleOBogldgIV1tYZqao8kZ474muAEDpd0";
    # };
    # x86_64-darwin = fetchurl {
    #   url = "https://github.com/stark81/VutronMusic/releases/download/v${version}/VutronMusic-mac-${version'}-x64.dmg";
    #   hash = "sha256-UHnEdoXT/vArSRKXPlfDYUUUMDyF2mnDsmJEjACW2vo=";
    # };
    # aarch64-darwin = fetchurl {
    #   url = "https://github.com/stark81/VutronMusic/releases/download/v${version}/VutronMusic-mac-${version'}-arm64.dmg";
    #   hash = "sha256-FaeumNmkPQYj9Ae2Xw/eKUuezR4bEdni8li+NRU9i1k=";
    # };
  };
  src =
    srcs.${stdenv.hostPlatform.system} or (throw "Unsupported system: ${stdenv.hostPlatform.system}");

  libraries = [
    alsa-lib
    libgcc.lib
    libxcb
    libgbm
    libxkbcommon
    libxshmfence
    libdrm
    libGL
    libnotify
    libpulseaudio
    libsecret
    libuuid
    libayatana-appindicator
    nss
    nspr
    mesa
    pciutils
    pipewire
    udev
    vulkan-loader
    gtk3
  ];

  meta = with lib; {
    description = "Good-looking third-party netease cloud music player";
    mainProgram = "vutron";
    homepage = "https://github.com/stark81/VutronMusic/";
    downloadPage = "https://github.com/stark81/VutronMusic/releases";
    license = licenses.mit;
    sourceProvenance = with sourceTypes; [binaryNativeCode];
    platforms = builtins.attrNames srcs;
  };
in
  if stdenv.hostPlatform.isDarwin
  then
    stdenv.mkDerivation {
      inherit
        pname
        version
        src
        meta
        ;

      nativeBuildInputs = [
      ];

      sourceRoot = ".";

      installPhase = ''
        runHook preInstall

        # mkdir -p $out/Applications
        # cp -r *.app $out/Applications
        #
        # makeWrapper $out/Applications/VutronMusic.app/Contents/MacOS/VutronMusic $out/bin/yesplaymusic
        #
        runHook postInstall
      '';
    }
  else
    stdenv.mkDerivation {
      inherit
        pname
        version
        src
        meta
        ;

      nativeBuildInputs = [
        autoPatchelfHook
        makeShellWrapper
        wrapGAppsHook3
        dpkg
      ];

      buildInputs = libraries;

      dontWrapGApps = true;

      installPhase = ''
        runHook preInstall

        mkdir -p $out/bin
        cp -r opt $out/opt
        cp -r usr/share $out/share

        # Remove musl prebuilt native addons so autoPatchelfHook resolves
        # shared libraries (e.g. libvips-cpp) against glibc builds and
        # does not fail on missing libc.musl.
        find $out/opt/VutronMusic/resources/app.asar.unpacked/node_modules \
          -iname '*musl*' -prune -exec rm -rf {} +

        substituteInPlace $out/share/applications/vutron.desktop \
          --replace-fail "/opt/VutronMusic/vutron" "$out/bin/vutron"

        runHook postInstall
      '';

      preFixup = ''
        makeShellWrapper $out/opt/VutronMusic/vutron $out/bin/vutron \
          "''${gappsWrapperArgs[@]}" \
          --argv0 "vutron" \
          --add-flags "\''${NIXOS_OZONE_WL:+\''${WAYLAND_DISPLAY:+--ozone-platform-hint=auto --enable-features=WaylandWindowDecorations --enable-wayland-ime=true}}" \
          --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath libraries}" \
          --suffix PATH : "${lib.makeBinPath [fontconfig util-linux]}"
      '';

      postFixup = ''
        # Replace bundled vulkan-loader with nixpkgs vulkan-loader
        rm -f $out/opt/VutronMusic/libvulkan.so.1
        ln -s -t $out/opt/VutronMusic "${lib.getLib vulkan-loader}/lib/libvulkan.so.1"

        # Patch bundled ANGLE libraries so they can dlopen libGL/vulkan/pciutils
        patchelf \
          --add-rpath "${lib.makeLibraryPath [libGL pciutils vulkan-loader]}" \
          $out/opt/VutronMusic/lib*GL*
      '';
    }
