{
  android-tools,
  autoPatchelfHook,
  cairo,
  callPackage,
  copyDesktopItems,
  dbus,
  gdk-pixbuf,
  glib,
  gtk3,
  lib,
  libayatana-appindicator,
  libei,
  libGL,
  libsoup_3,
  makeDesktopItem,
  makeShellWrapper,
  openssl,
  pipewire,
  runtimeShell,
  source ? callPackage ./source.nix { },
  stdenv,
  vulkan-loader,
  webkitgtk_4_1,
  wrapGAppsHook3,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "maaend";
  inherit (source) version src;

  unpackPhase = ''
    runHook preUnpack
    mkdir -p source
    tar -xzf "$src" -C source
    sourceRoot=source
    runHook postUnpack
  '';

  strictDeps = true;
  dontBuild = true;
  dontWrapGApps = true;
  # Skip autoPatchelf on Android minitouch binaries under maafw/MaaAgentBinary.
  dontAutoPatchelf = true;

  nativeBuildInputs = [
    autoPatchelfHook
    copyDesktopItems
    makeShellWrapper
    wrapGAppsHook3
  ];

  buildInputs = [
    cairo
    dbus
    gdk-pixbuf
    glib
    gtk3
    libei
    libsoup_3
    openssl
    pipewire
    stdenv.cc.cc.lib
    webkitgtk_4_1
  ];

  desktopItems = [
    (makeDesktopItem {
      name = "maaend";
      desktopName = "MaaEnd";
      comment = finalAttrs.meta.description;
      exec = "maaend %U";
      icon = "maaend";
      categories = [
        "Game"
        "Utility"
      ];
      startupWMClass = "MaaEnd";
    })
  ];

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/share/maaend"
    cp -r . "$out/share/maaend/"

    chmod +x \
      "$out/share/maaend/MaaEnd" \
      "$out/share/maaend/agent/cpp-algo" \
      "$out/share/maaend/agent/go-service"

    # Strip ~600 MiB of unstripped DWARF debug info from the prebuilt binaries.
    strip --strip-debug \
      "$out/share/maaend/MaaEnd" \
      "$out/share/maaend/agent/cpp-algo"

    install -Dm644 \
      "$out/share/maaend/locales/MaaEnd-Tiny.png" \
      "$out/share/pixmaps/maaend.png"

    # MXU resolves both read-only assets and writable config/debug directories
    # relative to /proc/self/exe (which resolves symlinks on Linux). Maintain a
    # writable runtime directory under XDG_DATA_HOME with symlinked assets and
    # a refreshed copy of the stripped launcher binary.
    install -Dm755 /dev/stdin "$out/libexec/maaend-launcher" <<EOF
    #!${runtimeShell}
    set -euo pipefail

    store_dir="$out/share/maaend"
    state_dir="\''${XDG_DATA_HOME:-\$HOME/.local/share}/maaend"
    stamp_file="\$state_dir/.nix-store-path"

    mkdir -p "\$state_dir"

    if [[ ! -f "\$stamp_file" || "\$(<"\$stamp_file")" != "$out" || ! -x "\$state_dir/MaaEnd" ]]; then
      for entry in "\$store_dir"/*; do
        name="\$(basename "\$entry")"
        if [[ "\$name" == "MaaEnd" ]]; then
          continue
        fi
        ln -sfn "\$entry" "\$state_dir/\$name"
      done

      tmp_bin="\$(mktemp "\$state_dir/.MaaEnd.XXXXXX")"
      install -m755 "\$store_dir/MaaEnd" "\$tmp_bin"
      mv -f "\$tmp_bin" "\$state_dir/MaaEnd"
      printf '%s\n' "$out" >"\$stamp_file"
    fi

    exec "\$state_dir/MaaEnd" "\$@"
    EOF

    runHook postInstall
  '';

  postFixup = ''
    addAutoPatchelfSearchPath "$out/share/maaend/maafw"
    addAutoPatchelfSearchPath "$out/share/maaend/bin"
    autoPatchelf \
      "$out/share/maaend/MaaEnd" \
      "$out/share/maaend/agent" \
      "$out/share/maaend/bin" \
      "$out/share/maaend/maafw"/*.so* \
      "$out/share/maaend/maafw/plugins"

    makeShellWrapper "$out/libexec/maaend-launcher" "$out/bin/maaend" \
      "''${gappsWrapperArgs[@]}" \
      --prefix LD_LIBRARY_PATH : "${
        lib.makeLibraryPath [
          libayatana-appindicator
          libGL
          vulkan-loader
        ]
      }" \
      --prefix PATH : "${lib.makeBinPath [ android-tools ]}"
  '';

  meta = {
    description = "Arknights: Endfield automation assistant powered by MaaFramework";
    homepage = "https://maaend.com";
    changelog = "https://github.com/MaaEnd/MaaEnd/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.agpl3Only;
    mainProgram = "maaend";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
