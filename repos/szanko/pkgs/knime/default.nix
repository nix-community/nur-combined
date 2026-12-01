# https://github.com/3nol/nix-knime
{ lib
, stdenv
, fetchurl
, makeWrapper
, makeDesktopItem
, autoPatchelfHook

  # JVM args appended at launch via --launcher.appendVmargs.
  # Override via .override { vmArgs = [ "-Xmx4g" ]; }
  , vmArgs ? [ 
    "-Djdk.http.auth.tunneling.disabledSchemes="
    "-Dorg.knime.js.cef.skip_windowless_chromium_initialization=true"
    # Hub/Server login: use the embedded CEF browser instead of the system
    # browser. An external browser spawned from KNIME inherits the wrapper's
    # env (GDK_BACKEND=x11, no WAYLAND_DISPLAY, LD_LIBRARY_PATH) and on a
    # Wayland session fails to reach the running instance, so the OAuth
    # redirect never arrives.
    "-Dcom.knime.explorer.server.use_cef_browser_for_authentication=true"
  ]

  # --- X11 ---
  # Lowercase names only exist in nixpkgs >= 25.11; fall back to xorg.* on older channels.
, xorg
, libx11 ? xorg.libX11 # (FAQ) used because of GDK_BACKEND=x11
, libxext ? xorg.libXext
, libxrender ? xorg.libXrender # Java2D
, libxtst ? xorg.libXtst # XTest
, libxi ? xorg.libXi # XInput
, libxcb ? xorg.libxcb
, libxcomposite ? xorg.libXcomposite
, libxdamage ? xorg.libXdamage
, libxfixes ? xorg.libXfixes
, libxrandr ? xorg.libXrandr

  # --- GTK / GLib ---
, gtk3
, glib
, glib-networking # GIO_EXTRA_MODULES
, gsettings-desktop-schemas # XDG_DATA_DIRS
, pango
, cairo
, at-spi2-core # covers atk + at-spi2-atk

  # --- Input & Audio ---
, ibus # (FAQ) prevents SWT/libgdk crash at GTK init
, alsa-lib

  # --- Chromium / CEF ---
, nss
, nspr
, cups
, dbus
, dbus-glib # libgconf-2.so.4 (bundled in CEF plugin) needs it
, libdrm
, mesa
, libGL # bundled CEF plugins link against libGL.so.1
, expat
, libxkbcommon
, wayland # bundled CEF plugins link against wayland, despite x11 backend
, zlib

  # --- Fonts ---
, fontconfig
  # freetype omitted, as bundled JRE ships its own

  # --- Miscellaneous ---
, libsecret # SWT-based plugin for secure-storage
, perl # dependency of autoPatchelfHook
}:

let
  pname = "knime";
  version = "5.12.0";
  os = "linux";
  arch = "x86_64";

  runtimeDeps = [
    stdenv.cc.cc.lib
    libx11
    libxext
    libxrender
    libxtst
    libxi
    libxcb
    libxcomposite
    libxdamage
    libxfixes
    libxrandr
    gtk3
    glib
    pango
    cairo
    at-spi2-core
    ibus
    alsa-lib
    nss
    nspr
    cups.lib
    dbus.lib
    dbus-glib
    libdrm
    mesa
    libGL
    expat
    libxkbcommon
    wayland
    zlib
    fontconfig
    libsecret
  ];

  desktopItem = makeDesktopItem {
    name = "knime";
    desktopName = "KNIME Analytics Platform";
    icon = "knime";
    exec = "knime %u";
    categories = [
      "Science"
      "Education"
    ];
    # .knwf/.knap use Eclipse-internal content-type APIs, not freedesktop MIME
    mimeTypes = [ "x-scheme-handler/knime" ];
    startupNotify = true;
  };

  meta = {
    description = "Data analytics, reporting and integration platform";
    longDescription = ''
      KNIME Analytics Platform is the open source software for creating data-science
      workflows via a visual drag-and-drop node editor. It provides hundreds of nodes
      for data I/O, transformation, analysis, and visualization.
    '';
    homepage = "https://www.knime.com/knime-analytics-platform";
    license = with lib.licenses; [
      gpl3Only
      epl20
    ];
    maintainers =
      let m = lib.maintainers or {};
      in lib.optionals (m ? szanko) [ m.szanko ];
    mainProgram = "knime";
    platforms = [ "${arch}-${os}" ];
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };
in
stdenv.mkDerivation {
  inherit
    pname
    version
    desktopItem
    meta
    ;

  src = fetchurl {
    url = "https://download.knime.org/analytics-platform/${os}/knime_${version}.${os}.gtk.${arch}.tar.gz";
    hash = "sha256-GhPyExAFnPvyctTyTH+obEc+vuNQz+zXeYwQ2X25T6s=";
  };

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
    perl
  ];

  buildInputs = runtimeDeps;
  dontBuild = true;

  # libcef.so is bundled inside the CEF plugin dir and resolved from $out by autoPatchelf.
  # libc.so.8 is the DragonFly BSD JNA variant; the linux-x86-64 variant is used instead.
  autoPatchelfIgnoreMissingDeps = [
    "libcef.so"
    "libc.so.8"
  ];

  installPhase = ''
    runHook preInstall

    # Eclipse resolves knime.ini and all plugins relative to the launcher binary,
    # so the whole tree must stay together under lib/knime/.
    _lib="$out/lib/knime"
    mkdir -p "$_lib"
    cp -r . "$_lib"

    iconPlugin=$(find "$_lib/plugins" -maxdepth 1 -name "org.knime.product_${version}*" -type d | head -1)
    for size in 16 32 48 64 128 256; do
      install -Dm644 "$iconPlugin/icons/png/knime_$size.png" \
        "$out/share/icons/hicolor/''${size}x''${size}/apps/knime.png"
    done
    install -Dm444 -t "$out/share/applications" \
      "${desktopItem}/share/applications/"*

    # (FAQ) GDK_BACKEND=x11: Eclipse/SWT has incomplete Wayland support.
    # (FAQ) GTK_IM_MODULE=ibus: SWT/libgdk crashes without ibus at GTK init.
    # (FAQ) OZONE_PLATFORM=x11: CEF (Chromium) chooses its own platform backend
    #   independently of GDK_BACKEND. On a Wayland session CEF picks Wayland and
    #   crashes with SIGTRAP (ud2) in cef_wl_set_window_title. Force X11.
    # (FAQ) Unsetting WAYLAND_DISPLAY stops CEF auto-detecting the Wayland socket
    #   even if OZONE_PLATFORM is overridden elsewhere.
    # OSGi config is read-only in the Nix store; on first launch the wrapper
    # copies it to XDG_CONFIG_HOME and passes -configuration to Eclipse.
    # Nix store mtimes are all 1970, so Eclipse cannot tell that the install
    # changed after an upgrade and keeps a bundle cache pointing at old (possibly
    # garbage-collected) store paths. A stamp file records the store path; when
    # it changes, config.ini + bundles.info are refreshed and -clean is passed.
    # vmArgs must follow -vmargs (which must be last), otherwise the launcher
    # hands them to the application as plain program arguments.
    makeWrapper "$_lib/knime" "$out/bin/knime" \
      --set    GDK_BACKEND          x11 \
      --set    GTK_IM_MODULE        ibus \
      --set    OZONE_PLATFORM       x11 \
      --unset  WAYLAND_DISPLAY      \
      --set    KNIME_CONFIGURATION  "$_lib/configuration" \
      --prefix LD_LIBRARY_PATH      : "${lib.makeLibraryPath runtimeDeps}" \
      --prefix GIO_EXTRA_MODULES    : "${glib-networking}/lib/gio/modules" \
      --prefix XDG_DATA_DIRS        : "${gsettings-desktop-schemas}/share/gsettings-schemas/${gsettings-desktop-schemas.name}:${gtk3}/share/gsettings-schemas/${gtk3.name}" \
      --run    '_cfg="''${XDG_CONFIG_HOME:-$HOME/.config}/knime/configuration"' \
      --run    '_clean=' \
      --run    '[ -d "$_cfg" ] || { mkdir -p "''${_cfg%/*}"; cp -r "$KNIME_CONFIGURATION" "$_cfg"; chmod -R u+rw "$_cfg"; }' \
      --run    'if [ "$(cat "$_cfg/.nix-store-path" 2>/dev/null)" != "$KNIME_CONFIGURATION" ]; then
                  cp -f "$KNIME_CONFIGURATION/config.ini" "$_cfg/config.ini"
                  rm -rf "$_cfg/org.eclipse.equinox.simpleconfigurator"
                  cp -r "$KNIME_CONFIGURATION/org.eclipse.equinox.simpleconfigurator" "$_cfg/"
                  chmod -R u+rw "$_cfg"
                  printf "%s" "$KNIME_CONFIGURATION" > "$_cfg/.nix-store-path"
                  _clean=-clean
                fi' \
      --add-flags '-configuration "file://$_cfg" $_clean' \
      --append-flags "--launcher.appendVmargs -vmargs ${lib.escapeShellArgs vmArgs}"

    runHook postInstall
  '';
}
