{
  libayatana-appindicator,
  writeShellScriptBin,
  autoPatchelfHook,
  glib-networking,
  wrapGAppsHook3,
  vulkan-loader,
  webkitgtk_4_1,
  libxkbcommon,
  umu-launcher,
  bubblewrap,
  fontconfig,
  stdenvNoCC,
  gst_all_1,
  libsoup_3,
  fetchurl,
  freetype,
  wayland,
  libx11,
  libxcb,
  stdenv,
  libGL,
  _7zz,
  glib,
  gtk3,
  udev,
  lib,
}: let
  ver = lib.helper.read ./version.json;

  pname = "irori";
  inherit (ver) version;
  src = fetchurl (lib.helper.getPlatform stdenvNoCC.hostPlatform.system ver);

  meta = {
    description = "Native game launcher that gathers your game libraries around one fire";
    homepage = "https://irori.app";
    license = lib.licenses.gpl3Plus;
    maintainers = with lib.maintainers; [Prinky];
    mainProgram = "irori";
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
    sourceProvenance = [lib.sourceTypes.binaryNativeCode];
  };
in
  if stdenvNoCC.hostPlatform.isDarwin
  then
    stdenvNoCC.mkDerivation (lib.helper.mkDarwin {
      inherit pname version src meta;

      nativeBuildInputs = [_7zz];
    })
  else let
    bwrapFix = writeShellScriptBin "bwrap" ''
      args=()
      home=""
      while [ $# -gt 0 ]; do
        if [ "$1" = -- ]; then
          cfg="$home/.config/MangoHud"
          if [ -n "$home" ] && [ -d "$cfg" ] && [ ! -L "$cfg" ]; then
            args+=(--ro-bind "$cfg" "$cfg")
          fi
          args+=("$@")
          break
        fi
        if [ "$1" = --setenv ] && [ "$3" = --setenv ]; then
          args+=("$1" "$2" "")
          shift 2
          continue
        fi
        if [ "$1" = --setenv ] && [ "$2" = HOME ]; then
          home="$3"
        fi
        args+=("$1")
        shift
        if [ "''${args[-1]}" = --tmpfs ] && [ "$1" = /run ]; then
          args+=("$1" --ro-bind-try /run/current-system /run/current-system)
          shift
        fi
      done
      exec ${bubblewrap}/bin/bwrap "''${args[@]}"
    '';
  in
    stdenv.mkDerivation rec {
      inherit pname version src meta;

      sourceRoot = "Irori";

      nativeBuildInputs = [
        autoPatchelfHook
        wrapGAppsHook3
      ];

      buildInputs = [
        gst_all_1.gst-plugins-base
        gst_all_1.gst-plugins-good
        gst_all_1.gst-plugins-bad
        libayatana-appindicator
        gst_all_1.gst-libav
        gst_all_1.gstreamer
        stdenv.cc.cc.lib
        glib-networking
        vulkan-loader
        webkitgtk_4_1
        libxkbcommon
        fontconfig
        libsoup_3
        freetype
        wayland
        libx11
        libxcb
        libGL
        glib
        gtk3
        udev
      ];

      runtimeDependencies = map lib.getLib buildInputs;

      dontConfigure = true;
      dontBuild = true;

      installPhase = ''
        runHook preInstall

        install -Dm755 irori irori-sign-in irori-session -t $out/bin
        install -Dm644 app.irori.Irori.desktop irori-session.desktop -t $out/share/applications
        install -Dm644 app.irori.Irori.svg -t $out/share/icons/hicolor/scalable/apps
        install -Dm644 app.irori.Irori.metainfo.xml -t $out/share/metainfo
        install -Dm644 LICENSE -t $out/share/licenses/irori

        runHook postInstall
      '';

      preFixup = ''
        gappsWrapperArgs+=(
          --prefix PATH : ${lib.makeBinPath ([bwrapFix] ++ lib.optional stdenv.hostPlatform.isx86 umu-launcher)}
          --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath [vulkan-loader]}
        )
      '';

      doInstallCheck = true;
      installCheckPhase = ''
        runHook preInstallCheck

        HOME=$(mktemp -d) $out/bin/irori --version | grep -F "${version}"

        runHook postInstallCheck
      '';
    }
