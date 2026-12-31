{
  lib,
  stdenv,
  fetchurl,
  buildFHSEnv,
  bubblewrap,
  runCommand,
  dpkg,
  writeShellScript,
  writeShellApplication,
  python3,
  curl,
  git,
  cutefish-toolkit,
}:

let
  arch =
    {
      x86_64-linux = "amd64";
      aarch64-linux = "arm64";
    }
    .${stdenv.hostPlatform.system};
  sources = lib.importJSON ../../../pkgs/desktops/cutefish/reef-sources.json;
  inherit (sources.reef.${arch}) version;
  fetchDeb = source: fetchurl { inherit (source) url hash; };
  debs = map fetchDeb (
    [
      sources.reef.${arch}
      sources.webkit.${arch}
    ]
    ++ (import ./debian-compat.nix).${arch}
  );

  payload = runCommand "cutefish-reef-payload-${version}" { nativeBuildInputs = [ dpkg ]; } ''
    for deb in ${lib.escapeShellArgs debs}; do
      dpkg-deb -x "$deb" .
    done
    mv usr/lib/*-linux-gnu usr/lib/debian
    mkdir -p "$out"
    cp -a usr/. "$out/"
  '';

  webkitBwrap = writeShellScript "cutefish-webkit-bwrap" ''
    exec ${lib.getExe bubblewrap} \
      --ro-bind ${builtins.storeDir} ${builtins.storeDir} \
      --ro-bind-try /run/current-system /run/current-system \
      --ro-bind-try /run/opengl-driver/lib /run/opengl-driver/lib \
      --ro-bind-try /run/opengl-driver/share /run/opengl-driver/share "$@"
  '';

  launch = writeShellScript "cutefish-reef-launch" ''
    case "''${1-}" in
      --diagnose) shift; exec /usr/bin/reef-diagnose "$@" ;;
      --install-package) shift; exec /usr/libexec/cutefish-reef/reef-install-package "$@" ;;
      --thumbnail)
        shift
        exec /usr/bin/reef /usr/lib/cutefish-reef/usr/libexec/icon-thumbnailer "$@" -ReefHeadless YES
        ;;
      *) exec /usr/bin/reef "$@" ;;
    esac
  '';
in
# WebKit's subprocess and sandbox helper paths are compiled into the Debian
# binary. Keep those paths available without changing the host filesystem.
buildFHSEnv {
  pname = "cutefish-reef";
  inherit version;
  executableName = "reef";
  runScript = launch;

  targetPkgs = pkgs: [
    payload
    cutefish-toolkit
    pkgs.stdenv.cc.cc.lib
    pkgs.llvmPackages_19.clang-unwrapped.lib
    pkgs.llvmPackages_19.llvm.lib
    pkgs.brotli
    pkgs.cups
    pkgs.curl
    pkgs.expat
    pkgs.fontconfig
    pkgs.freetype
    pkgs.glib
    pkgs.gst_all_1.gstreamer
    pkgs.gst_all_1.gst-plugins-base
    pkgs.gst_all_1.gst-plugins-good
    pkgs.gst_all_1.gst-plugins-bad
    pkgs.gst_all_1.gst-libav
    pkgs.harfbuzz
    pkgs.harfbuzzFull
    pkgs.libhwy
    pkgs.hyphen
    pkgs.icu76
    pkgs.lcms2
    pkgs.libavif
    pkgs.libdrm
    pkgs.libepoxy
    pkgs.libexttextcat
    pkgs.libgbm
    pkgs.libglvnd
    pkgs.libjpeg_turbo
    pkgs.libpng
    pkgs.libpsl
    pkgs.libpulseaudio
    pkgs.libseccomp
    pkgs.libsndfile
    pkgs.libva
    pkgs.libwebp
    pkgs.libxkbcommon
    pkgs.libxml2_13
    pkgs.libxslt
    pkgs.openjpeg
    pkgs.openssl
    pkgs.pipewire
    pkgs.sqlite
    pkgs.systemd
    pkgs.wayland
    pkgs.xdg-dbus-proxy
    pkgs.xz
    pkgs.zlib
  ];

  # The nested WebKit sandbox needs the targets of the FHS symlinks.
  extraBuildCommands = ''
    ln -s ${webkitBwrap} "$out/usr/bin/bwrap"
  '';

  profile = ''
    export LD_LIBRARY_PATH=/usr/lib/debian:/usr/lib/cutefish-reef/host:/usr/lib/cutefish-reef/lib
    export GST_PLUGIN_SYSTEM_PATH_1_0=/usr/lib/gstreamer-1.0
  '';

  # The compositor identifies Reef by its real executable path, which is the
  # payload binary inside the FHS environment. Expose that path under a stable
  # name in the system profile.
  extraInstallCommands = ''
    mkdir -p "$out/bin"
    ln -s ${payload}/bin/reef "$out/bin/reef-real"

    mkdir -p "$out/share"
    cp -r --no-preserve=mode ${payload}/share/{applications,doc,thumbnailers} "$out/share/"
    substituteInPlace "$out/share/applications/cutefish-reef.desktop"       --replace-fail /usr/bin/reef "$out/bin/reef"
    substituteInPlace "$out/share/applications/cutefish-reef-installer.desktop"       --replace-fail "Exec=/usr/libexec/cutefish-reef/reef-install-package %f" "Exec=$out/bin/reef --install-package %f"       --replace-fail "TryExec=/usr/libexec/cutefish-reef/reef-install-package" "TryExec=$out/bin/reef"
    substituteInPlace "$out/share/thumbnailers/cutefish-reef.thumbnailer"       --replace-fail "/usr/bin/reef /usr/lib/cutefish-reef/usr/libexec/icon-thumbnailer %i %o %s -ReefHeadless YES"         "$out/bin/reef --thumbnail %i %o %s"       --replace-fail "TryExec=/usr/bin/reef" "TryExec=$out/bin/reef"
  '';

  passthru.updateScript = writeShellApplication {
    name = "update-cutefish-reef";
    runtimeInputs = [
      python3
      curl
      git
    ];
    text = "exec python3 ${../../../pkgs/desktops/cutefish/update-reef.py}";
  };

  meta = {
    description = "Cutefish compatibility layer for running Mac applications";
    homepage = "https://cutefish.org/reef/";
    license = lib.licenses.bsd3;
    mainProgram = "reef";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };
}
