# Studio consumes the Linux toolchain. Building the toolchain never requires
# the Mac IDE, IntelliJ IDEA, a GUI launcher or a Studio login.
{
  lib,
  stdenv,
  fetchurl,
  callPackage,
  runCommand,
  makeWrapper,
  bash,
  coreutils,
  findutils,
  gnugrep,
  gnused,
  gawk,
  gnutar,
  gzip,
  unzip,
  libarchive,
  _7zz,
  python3,
  jq,
  patchelf,
  binutils,
  autoPatchelfHook,
  alsa-lib,
  at-spi2-core,
  cairo,
  cups,
  dbus,
  expat,
  fontconfig,
  freetype,
  glib,
  libGL,
  libdrm,
  libgbm,
  libice,
  libpng,
  libpulseaudio,
  libsm,
  libx11,
  libxcb,
  libxcb-image,
  libxcb-keysyms,
  libxcb-render-util,
  libxcb-wm,
  libxcomposite,
  libxcursor,
  libxdamage,
  libxext,
  libxfixes,
  libxi,
  libxkbcommon,
  libxrandr,
  libxrender,
  libxtst,
  libxxf86vm,
  nspr,
  nss,
  pango,
  udev,
  wayland,
  zlib,
  hdx,
  home ? builtins.getEnv "HOME",
  archives ? callPackage ./archives.nix { inherit hdx home; },
  deveco-command-line-tools ? callPackage ../deveco-command-line-tools {
    inherit (archives) version;
    src = archives.cliZip;
  },
  macZip ? null,
  cliZip ? null,
}:
let
  inherit (archives) version;
  ideaVersion = "2026.1.3";
  clt = if cliZip == null then deveco-command-line-tools
        else deveco-command-line-tools.override { src = cliZip; };
  ready = macZip != null || archives.ready;
  mac = if macZip != null then macZip else archives.macZip;
  loginMessage = "Import the DevEco Studio and Command Line Tools ZIPs or run hdx auth login.";
  skipMessage = "DevEco Studio requires the local archives. Rebuild with --impure to use them.";

  tools = [
    autoPatchelfHook
    bash
    coreutils
    findutils
    gnugrep
    gnused
    gawk
    gnutar
    gzip
    unzip
    libarchive
    _7zz
    python3
    jq
    patchelf
    binutils
  ];

  upstream = callPackage ./linux.nix { };
  idea = fetchurl {
    url = "https://download.jetbrains.com/idea/idea-${ideaVersion}.tar.gz";
    sha256 = "a6f049716da1d09d9e0ec1500c60bf01a5ff8a0fe2419178dd1ff2fdb2b77563";
  };
  # Huawei's App Analyzer falls back to a venv path tied to this patch version.
  cpython = fetchurl {
    url = "https://github.com/astral-sh/python-build-standalone/releases/download/20250409/cpython-3.12.10+20250409-x86_64-unknown-linux-gnu-install_only.tar.gz";
    sha256 = "e9cf6f7da499a4400ba30ae1da8f7ef25ce97827bd8c1084717aa05438035186";
  };

  pname = "deveco-studio";
  outputs = [ "out" "cli" ];
  meta = {
    description = "Huawei DevEco Studio assembled for Linux";
    homepage = "https://github.com/alex3236/devecostudio-linux";
    license = lib.licenses.unfree;
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "devecostudio";
    outputsToInstall = [ "out" ];
    # Give standalone tools precedence over the legacy ^cli links.
    priority = 6;
  };

  # Keep plugin selection out of the IDE derivation.
  withPlugins = plugins:
    let
      selected = lib.unique plugins;
      ascf = lib.findFirst (p: p.pname == "deveco-ascf-plugin") null selected;
      paths = lib.concatMapStringsSep ":" (p: "${p}/${p.pluginDir}") (lib.remove ascf selected);
      # ASCF rewrites template icons using PathManager.getPluginsPath().
      # Only its template files need to be writable. Stage them atomically
      # outside the regular plugin directory and never replace user files.
      setup = lib.optionalString (ascf != null) ''
        root="''${XDG_DATA_HOME:-$HOME/.local/share}/nur-packages/deveco-studio/${builtins.baseNameOf ascf.outPath}"
        if [[ ! -d "$root/ascf-support-plugin" ]]; then
          (
            umask 077
            export PATH=${lib.makeBinPath [ coreutils ]}
            mkdir -p "$root"
            tmp=$(mktemp -d "$root.tmp.XXXXXXXX")
            trap 'rm -rf "$tmp"' EXIT
            src=${ascf}/${ascf.pluginDir}/lib
            mkdir "$tmp/lib"
            ln -s "$src"/*.jar "$tmp/lib/"
            cp -R "$src/templates" "$tmp/lib/"
            chmod -R u+rwX "$tmp/lib/templates"
            mv -Tn "$tmp" "$root/ascf-support-plugin"
          )
        fi
        set -- "-Didea.plugins.path=$root" "$@"
      '';
    in
    if plugins == [ ] then assemble else
    runCommand "deveco-studio-with-plugins-${version}" {
      inherit meta version;
      nativeBuildInputs = [ makeWrapper ];
      passthru = assemble.passthru // { inherit plugins; };
    } ''
      mkdir -p "$out/bin" "$out/share/applications"
      makeWrapper ${assemble}/bin/devecostudio "$out/bin/devecostudio" \
        --run ${lib.escapeShellArg setup} \
        ${lib.optionalString (paths != "") "--add-flag ${lib.escapeShellArg "-Dplugin.path=${paths}"}"}
      substitute ${assemble}/share/applications/devecostudio.desktop \
        "$out/share/applications/devecostudio.desktop" \
        --replace-fail 'Exec=${assemble}/opt/devecostudio/bin/devecostudio.sh' "Exec=$out/bin/devecostudio"
    '';

  assemble = stdenv.mkDerivation {
    inherit pname version outputs meta;

    dontUnpack = true;
    dontStrip = true;

    nativeBuildInputs = tools;
    buildInputs = [
      stdenv.cc.cc.lib
      alsa-lib
      fontconfig
      freetype
      glib
      libGL
      libdrm
      libgbm
      libice
      libpng
      libpulseaudio
      libsm
      libx11
      libxcb
      libxcb-image
      libxcb-keysyms
      libxcb-render-util
      libxcb-wm
      libxext
      libxi
      libxkbcommon
      libxrender
      libxtst
      libxxf86vm
      wayland
      zlib
      # The IDEA runtime can also contain the JCEF browser.
      at-spi2-core
      cairo
      cups
      dbus
      expat
      libxcomposite
      libxcursor
      libxdamage
      libxfixes
      libxrandr
      nspr
      nss
      pango
      udev
    ];
    dontPatchELF = true;
    dontAutoPatchelf = true;
    # Some native libraries have relative search paths. Scanning them
    # recursively can pick up IDEA's temporary remote-dev-server libraries.
    autoPatchelfFlags = [ "--ignore-existing" ];

    macZip = mac;
    cltRoot = "${clt}/opt/command-line-tools";
    cltExtra = "${clt.extras}/opt/command-line-tools-extras";
    cltEmulator = "${clt.emulator}/opt/emulator";
    cltSdk = "${clt.sdk}/share/sdk";
    inherit upstream idea cpython;

    buildPhase = ''
      runHook preBuild
      work=$TMPDIR/deveco-src
      rm -rf "$work"
      mkdir -p "$work/build/downloads" "$TMPDIR/home"
      cp -a "$upstream"/. "$work"/
      chmod -R u+w "$work"
      chmod +x "$work/build.sh"
      # Let Device Manager manage image locations. Never create or replace
      # ~/Library/Huawei/Sdk, or accept the emulator agreement on first run.
      substituteInPlace "$work/scripts/devecostudio.sh" \
        --replace-fail 'awk ' '${lib.getExe gawk} ' \
        --replace-fail 'unzip -p' '${lib.getExe unzip} -p' \
        --replace-fail 'mkdir -p "$HOME/Library/Huawei"' "" \
        --replace-fail 'ln -sfn "$HOME/.Huawei/Sdk" "$HOME/Library/Huawei/Sdk"' ""
      : > "$work/scripts/emulator-wrapper-patch.sh"
      # p7zip reports a spurious HFS headers error for the signed DMG.
      # Use current 7-Zip and retain the upstream pipefail check.
      substituteInPlace "$work/PKGBUILD" --replace-fail '7z x -y' '7zz x -y'
      ln -s "$macZip" "$work/devecostudio-mac.zip"
      mkdir -p "$work/build/src"
      ln -s "$cltRoot" "$work/build/src/command-line-tools"
      patch -d "$work" -p1 < ${./reuse-tools.patch}
      ln -s "$idea" "$work/build/downloads/idea-${ideaVersion}.tar.gz"
      ln -s "$cpython" "$work/build/downloads/cpython-3.12.10+20250409-x86_64-unknown-linux-gnu-install_only.tar.gz"
      (
        cd "$work"
        export HOME=$TMPDIR/home
        bash ./build.sh --no-tarball
      )
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      stage="$TMPDIR/deveco-src/build/pkg"
      app="$out/opt/devecostudio"
      desktop="$out/share/applications/devecostudio.desktop"
      # Ignore the Arch /usr/bin links, including the unconditional hdc.
      mkdir -p "$out/opt" "$out/bin" "$cli/bin"
      mv "$stage/opt/devecostudio" "$app"
      # The Mac bundle's CodeGenie has the same plugin ID as the optional
      # Linux package but only ships a Darwin LanceDB binding.
      rm -rf "$app/plugins/deveco-code-plugin"
      install -Dm644 "$stage/usr/share/applications/devecostudio.desktop" "$desktop"
      substituteInPlace "$desktop" "$app/bin/"{devecostudio,install-extra-sdk,patch-extra-sdk}.sh \
        "$app/plugins/app-analyzer/lib/python/bin/python3" \
        --replace-fail /opt/devecostudio "$app"
      ln -s "$app/bin/devecostudio.sh" "$out/bin/devecostudio"

      # Keep the original ^cli output for consumers of older flakes.
      for tool in hvigorw ohpm hstack hcodelinter hdc; do
        ln -s "${clt}/bin/$tool" "$cli/bin/$tool"
      done
      ln -s "${clt.emulator}/bin/hemulator" "$cli/bin/hemulator"
      ln -s "${clt.extras}/bin/harktsdoc" "$cli/bin/harktsdoc"
      runHook postInstall
    '';

    # Fix Linux host binaries without touching the SDK's target sysroots
    # or relying on a system-wide nix-ld / LD_LIBRARY_PATH configuration.
    postFixup = ''
      app="$out/opt/devecostudio"
      py="$app/plugins/app-analyzer/lib/python"
      addAutoPatchelfSearchPath --no-recurse "$app/jbr/lib" "$app/jbr/lib/server" "$py/lib"
      autoPatchelf "$app/bin/devecostudio" "$app/bin/fsnotifier" "$app/lib" "$app/jbr" "$py/bin/python3."*
      # AWT loads fontconfig dynamically, so java -version alone succeeds
      # even if creating the first IDE window would fail.
      patchelf --add-rpath "${lib.makeLibraryPath [ fontconfig dbus glib ]}" "$app/jbr/lib/libawt.so"
      patchelf --add-rpath "${lib.makeLibraryPath [ freetype ]}" "$app/jbr/lib/libfontmanager.so"
      patchelf --add-rpath "${lib.makeLibraryPath [ libGL libxcomposite libxrandr cups glib ]}" \
        "$app/jbr/lib/libawt_xawt.so"
    '';

    doInstallCheck = true;
    installCheckPhase = ''
      runHook preInstallCheck
      export HOME="$TMPDIR/check-home"
      mkdir -p "$HOME"
      test "$(ls -A "$out/bin")" = devecostudio
      test -x "$out/bin/devecostudio"
      test ! -e "$out/usr"
      test ! -e "$out/etc"
      app="$out/opt/devecostudio"
      test ! -e "$app/plugins/deveco-code-plugin"
      grep -Fx "Exec=$app/bin/devecostudio.sh" "$out/share/applications/devecostudio.desktop"
      if grep -E '^[^#]*(Library/Huawei/Sdk|-license accept)' \
        "$app/bin/devecostudio.sh" "$app/tools/bin/Emulator"; then
        echo "Unexpected emulator setup in a launcher" >&2
        exit 1
      fi
      test "$(readlink -f "$app/sdk")" = "$cltSdk"
      test "$(readlink -f "$app/tools/hvigor")" = "$cltRoot/hvigor"
      test -x "$app/jbr/Contents/Home/bin/java"
      patchelf --print-rpath "$app/jbr/lib/libawt.so" | grep -F "${lib.getLib fontconfig}/lib"
      if find "$app/jbr" "$app/lib" "$py/bin" -type f -name '*.so*' \
        -exec grep -alF "$TMPDIR/" {} + | grep .; then
        echo "A native library refers to the temporary build directory" >&2
        exit 1
      fi
      for tool in hvigorw ohpm hstack hcodelinter hemulator harktsdoc hdc; do
        test -x "$cli/bin/$tool"
      done
      for tool in diff node npm java clang; do
        test ! -e "$cli/bin/$tool"
      done
      "$app/jbr/bin/java" -version
      "$app/plugins/app-analyzer/lib/python/bin/python3" --version
      "$cli/bin/hdc" -v
      "$cli/bin/ohpm" -v
      "$cli/bin/hvigorw" --version
      runHook postInstallCheck
    '';

    passthru = {
      inherit withPlugins;
      installMode = if ready then "install" else if archives.impure then "login" else "skip";
      installMessage = if ready then "" else if archives.impure then loginMessage else skipMessage;
      archivesReady = ready;
      commandLineTools = clt;
    };
  };

in
assemble
