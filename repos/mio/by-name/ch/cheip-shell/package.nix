{
  lib,
  stdenv,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  makeWrapper,
  wrapGAppsHook4,
  gobject-introspection,
  callPackage,
  nix-update-script,
  # Native build libraries for cheip-shell (LinuxKMS + libseat + libinput + FemtoVG + GStreamer)
  udev,
  libinput,
  libdrm,
  libgbm,
  mesa,
  libglvnd,
  libxkbcommon,
  fontconfig,
  seatd,
  wayland,
  gst_all_1,
  # Companion browser (cheip-web) & portal (cheip-portal)
  python3,
  gtk4,
  webkitgtk_6_0,
  glib,
  # Runtime tools & data
  mupdf,
  ffmpeg-headless,
  espeak-ng,
  wl-clipboard,
  bubblewrap,
  yt-dlp,
  nodejs,
  networkmanager,
  bluez,
  alsa-utils,
  modemmanager,
  power-profiles-daemon,
  systemd,
  dbus,
  coreutils,
  util-linux,
  gnugrep,
  gnused,
  gawk,
  tzdata,
  mobile-broadband-provider-info,
  iio-sensor-proxy,
  xdg-desktop-portal,
}:

let
  pythonEnv = python3.withPackages (ps: [ ps.pygobject3 ]);

  gstPlugins = [
    gst_all_1.gstreamer
    gst_all_1.gst-plugins-base
    gst_all_1.gst-plugins-good
    gst_all_1.gst-plugins-bad
    gst_all_1.gst-libav
  ];

  gstPluginPath = lib.makeSearchPath "lib/gstreamer-1.0" gstPlugins;

  dlopenLibraryPath = lib.makeLibraryPath [
    libglvnd
    mesa
    libgbm
    libdrm
    libxkbcommon
    wayland
  ];
in
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "cheip-shell";
  version = "0.6.42";

  src = fetchFromGitHub {
    owner = "cheipstudio-cmyk";
    repo = "cheip-os";
    tag = "v${finalAttrs.version}";
    hash = "sha256-//hJvH6n3p9oxBeBt+w8T2921stUJNFU9rIFreFlU/U=";
  };

  cargoRoot = "shell";
  buildAndTestSubdir = "shell";

  cargoHash = "sha256-lQG9JFynHcWHYoU0o0yQsRVJwjAE8jEzZeunYoR57S8=";

  cargoPatches = [
    ./enable-libseat.patch
  ];

  patches = [
    ./nixos-desktop.patch
  ];

  postPatch = ''
    substituteInPlace shell/src/ctl_wl.rs \
      --replace-fail '"/usr/bin/cheip-web"' "\"$out/bin/cheip-web\"" \
      --replace-fail '"/usr/share/xdg-desktop-portal/portals/cheip.portal"' "\"$out/share/xdg-desktop-portal/portals/cheip.portal\"" \
      --replace-fail '"/usr/libexec/xdg-desktop-portal"' '"${xdg-desktop-portal}/libexec/xdg-desktop-portal"'

    substituteInPlace shell/src/ctl_store.rs \
      --replace-fail '"/usr/share/cheip/shots"' "\"$out/share/cheip/shots\""

    substituteInPlace shell/src/ctl_clock.rs \
      --replace-fail '"/usr/share/zoneinfo/zone1970.tab"' '"${tzdata}/share/zoneinfo/zone1970.tab"' \
      --replace-fail '"/usr/share/zoneinfo/zone.tab"' '"${tzdata}/share/zoneinfo/zone.tab"' \
      --replace-fail '":/usr/share/zoneinfo/{tz}"' '":${tzdata}/share/zoneinfo/{tz}"'

    substituteInPlace shell/src/system.rs \
      --replace-fail '"/usr/libexec/cheip/cheip-helper"' "\"$out/libexec/cheip/cheip-helper\"" \
      --replace-fail '["/usr/share/zoneinfo/zone.tab", "/usr/share/zoneinfo/zone1970.tab"]' \
        '["/etc/zoneinfo/zone.tab", "/etc/zoneinfo/zone1970.tab", "${tzdata}/share/zoneinfo/zone.tab", "${tzdata}/share/zoneinfo/zone1970.tab"]'

    substituteInPlace shell/src/ctl_settings.rs \
      --replace-fail '"/usr/libexec/cheip/cheip-helper"' "\"$out/libexec/cheip/cheip-helper\""

    substituteInPlace shell/src/controller.rs \
      --replace-fail '"/usr/libexec/cheip/cheip-helper"' "\"$out/libexec/cheip/cheip-helper\""

    substituteInPlace shell/src/modem.rs \
      --replace-fail '"/usr/share/mobile-broadband-provider-info/serviceproviders.xml"' \
        '"${mobile-broadband-provider-info}/share/mobile-broadband-provider-info/serviceproviders.xml"'

    substituteInPlace shell/src/sensorproxy.rs \
      --replace-fail '"/usr/libexec/iio-sensor-proxy"' \
        '"${iio-sensor-proxy}/libexec/iio-sensor-proxy"'

    substituteInPlace system/portal/org.freedesktop.impl.portal.desktop.cheip.service \
      --replace-fail 'Exec=/usr/libexec/cheip/cheip-portal' \
        "Exec=$out/libexec/cheip/cheip-portal"

    substituteInPlace system/plymouth/cheip/cheip.plymouth \
      --replace-fail '/usr/share/plymouth/themes/cheip' \
        "$out/share/plymouth/themes/cheip"

    substituteInPlace system/90-cheip.rules \
      --replace-fail '/bin/chgrp' '${coreutils}/bin/chgrp' \
      --replace-fail '/bin/chmod' '${coreutils}/bin/chmod'
  '';

  dontWrapGApps = true;

  nativeBuildInputs = [
    pkg-config
    makeWrapper
    wrapGAppsHook4
    gobject-introspection
  ];

  buildInputs = [
    udev
    libinput
    libdrm
    libgbm
    mesa
    libglvnd
    libxkbcommon
    fontconfig
    seatd
    wayland
    gtk4
    webkitgtk_6_0
    glib
    pythonEnv
  ]
  ++ gstPlugins;

  buildNoDefaultFeatures = true;
  buildFeatures = [ "device" ];
  cargoBuildFlags = [
    "--bin"
    "cheip-shell"
  ];
  cargoTestFlags = [ "--lib" ];

  # Upstream tests exercise pure Rust logic; audio/media tests expect fakesink
  # and GStreamer plugins available in the test environment.
  preCheck = ''
    export GST_PLUGIN_SYSTEM_PATH_1_0="${gstPluginPath}"
    export CHEIP_AUDIO_SINK="fakesink"
    export HOME="$TMPDIR/cheip-test-home"
    mkdir -p "$HOME"
  '';

  postInstall = ''
    # Companion browser (WebKitGTK 6.0 / GTK 4)
    install -Dm755 system/cheip-web/cheip-web "$out/bin/cheip-web"
    substituteInPlace "$out/bin/cheip-web" \
      --replace-fail '#!/usr/bin/python3' '#!${pythonEnv}/bin/python3'

    # XDG Desktop Portal file-chooser backend
    install -Dm755 system/portal/cheip-portal "$out/libexec/cheip/cheip-portal"
    substituteInPlace "$out/libexec/cheip/cheip-portal" \
      --replace-fail '#!/usr/bin/python3' '#!${pythonEnv}/bin/python3'
    install -Dm644 system/portal/cheip.portal "$out/share/xdg-desktop-portal/portals/cheip.portal"
    install -Dm644 system/portal/cheip-portals.conf "$out/share/xdg-desktop-portal/cheip-portals.conf"
    install -Dm644 system/portal/org.freedesktop.impl.portal.desktop.cheip.service \
      "$out/share/dbus-1/services/org.freedesktop.impl.portal.desktop.cheip.service"

    # NixOS-native session launcher & system helper
    install -Dm755 ${./cheip-session.sh} "$out/bin/cheip-session"
    substituteInPlace "$out/bin/cheip-session" \
      --replace-fail '@runtimeShell@' '${stdenv.shell}' \
      --replace-fail '@out@' "$out"

    install -Dm755 ${./cheip-helper.sh} "$out/libexec/cheip/cheip-helper"
    substituteInPlace "$out/libexec/cheip/cheip-helper" \
      --replace-fail '@runtimeShell@' '${stdenv.shell}'

    # Wayland session entry for display managers (SDDM, GDM, LightDM, greetd, cutefish-dm)
    mkdir -p "$out/share/wayland-sessions"
    cat > "$out/share/wayland-sessions/cheip.desktop" <<EOF
    [Desktop Entry]
    Name=Cheip OS
    Comment=Touchscreen desktop environment in Rust and Slint
    Exec=$out/bin/cheip-session
    TryExec=$out/bin/cheip-shell
    Type=Application
    DesktopNames=cheip
    EOF

    # Store app preview screenshots
    for f in system/shots/*.jpg; do
      [ -e "$f" ] && install -Dm644 "$f" "$out/share/cheip/shots/$(basename "$f")"
    done

    # udev, polkit, and Plymouth theme assets
    install -Dm644 system/90-cheip.rules "$out/lib/udev/rules.d/90-cheip.rules"
    install -Dm644 system/cheip-sensors.rules "$out/share/polkit-1/rules.d/50-cheip-sensors.rules"
    install -Dm644 system/cheip-network.rules "$out/share/polkit-1/rules.d/50-cheip-network.rules"
    for f in system/plymouth/cheip/*; do
      install -Dm644 "$f" "$out/share/plymouth/themes/cheip/$(basename "$f")"
    done
  '';

  postFixup = ''
    wrapProgram "$out/bin/cheip-shell" \
      --prefix GST_PLUGIN_SYSTEM_PATH_1_0 : "${gstPluginPath}" \
      --prefix PATH : "${
        lib.makeBinPath [
          mupdf
          ffmpeg-headless
          espeak-ng
          wl-clipboard
          bubblewrap
          networkmanager
          bluez
          alsa-utils
          modemmanager
          systemd
          dbus
          coreutils
          util-linux
        ]
      }" \
      --suffix LD_LIBRARY_PATH : "${dlopenLibraryPath}"

    wrapProgram "$out/bin/cheip-web" \
      "''${gappsWrapperArgs[@]}" \
      --prefix GST_PLUGIN_SYSTEM_PATH_1_0 : "${gstPluginPath}" \
      --prefix PATH : "${
        lib.makeBinPath [
          yt-dlp
          nodejs
          coreutils
        ]
      }"

    wrapProgram "$out/libexec/cheip/cheip-portal" \
      "''${gappsWrapperArgs[@]}"

    wrapProgram "$out/libexec/cheip/cheip-helper" \
      --prefix PATH : "${
        lib.makeBinPath [
          systemd
          networkmanager
          bluez
          util-linux
          power-profiles-daemon
          coreutils
        ]
      }"

    wrapProgram "$out/bin/cheip-session" \
      --prefix PATH : "${
        lib.makeBinPath [
          dbus
          systemd
          coreutils
          gnugrep
          gnused
          gawk
        ]
      }"
  '';

  passthru = {
    providedSessions = [ "cheip" ];
    updateScript = nix-update-script { };
    tests.vm = callPackage ./vm-test.nix {
      cheip-shell = finalAttrs.finalPackage;
    };
  };

  meta = {
    description = "Touchscreen desktop environment and Wayland shell from Cheip OS (Rust + Slint)";
    homepage = "https://cheipstudio-cmyk.github.io/cheip-os/";
    license = lib.licenses.gpl3Plus;
    platforms = lib.platforms.linux;
    mainProgram = "cheip-session";
  };
})
