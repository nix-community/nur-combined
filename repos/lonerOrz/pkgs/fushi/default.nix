{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchurl,
  copyDesktopItems,
  makeDesktopItem,
  makeWrapper,
  writeTextDir,
  runCommand,
  addDriverRunpath,
  flutter,
  rustPlatform,
  applyPatches,
  fetchzip,
  stdenvNoCC,
  openssl,
  libunwind,
  zstd,
  jq,
  python3,
  patch,
  patchelf,
  unzip,
  pkg-config,
  cmake,
  ninja,
  glib,
  gtk3,
  gdk-pixbuf,
  atk,
  cairo,
  pango,
  fontconfig,
  gst_all_1,
  wayland,
  libdrm,
  libgbm,
  mesa,
  libsecret,
  libsoup_3,
  libpulseaudio,
  libepoxy,
  keybinder3,
  json-glib,
  libXi,
  libX11,
  libXcomposite,
  libXdamage,
  libXext,
  libXfixes,
  libXrandr,
  libXtst,
  webkitgtk_4_1,
  libwpe,
  libwpe-fdo,
  wpewebkit,
  libxkbcommon,
  orc,
  libass,
  mpv-unwrapped,
  sqlite,
  ffmpeg,
  pulseaudio,
  espeak-ng,
  zenity,
}:

let
  pname = "fushi";
  version = "3.4.2";
  buildNumber = 33142;
  licenseUrl = "https://raw.githubusercontent.com/hajisensai/Fushi/v${version}";

  src = fetchFromGitHub {
    owner = "hajisensai";
    repo = "Fushi";
    tag = "v${version}";
    hash = "sha256-2sNUp0p9Y/8mIFfKdPG87/EfCPKugqFS2zaciveXdDI=";
  };

  license = fetchurl {
    url = "${licenseUrl}/LICENSE";
    hash = "sha256-OXLcl0T2SZ8Pmy2/dmlvKuetivmyPd5m1q+Gyd+zaYY=";
  };
  additionalTerms = fetchurl {
    url = "${licenseUrl}/ADDITIONAL_TERMS.md";
    hash = "sha256-ItBdnb2BCtFQh2cJO/yOuKz2XST7NOsaZ4ClkoMTcKA=";
  };

  # ${src} is a derivation; fetch the same tag's lockfile at eval time to avoid IFD.
  pubspecLockFile = builtins.fetchurl {
    url = "${licenseUrl}/pubspec.lock";
    sha256 = "sha256-QN5uqEWTC9sto1eASAYnnc8qB5wh6tTToTpDGx72fbA=";
  };
  pubspecLock = import ./parse-pubspec-lock.nix (builtins.readFile pubspecLockFile);
  gitHashes = lib.importJSON ./git-hashes.json;

  # Directory names encode locked versions; assert them so stale overlays fail eval.
  hostedPatch =
    dirName:
    let
      match = builtins.match "([a-z0-9_]+)-([0-9][^+]*)" dirName;
    in
    assert lib.assertMsg (match != null) "Invalid ci-patches directory name: ${dirName}";
    {
      inherit dirName;
      version = builtins.elemAt match 1;
      path = "${src}/ci/patches/hosted/${dirName}";
    };

  mediaKitPatch = hostedPatch "media_kit-1.2.6";

  patchOverlay =
    patches:
    { version, src, ... }:
    assert lib.assertMsg (patches.version == version) ''
      ci-patches/${patches.dirName} targets ${patches.version}, but the lock resolves ${version}
    '';
    src.overrideAttrs (prev: {
      # pub2nix hosted sources are runCommand derivations, so genericBuild never
      # reaches postPatch; append to buildCommand instead.
      buildCommand = (prev.buildCommand or "") + ''
        cp -r ${patches.path}/. "$out"/
      '';
    });

  gitPatchSha = pubspecLock.packages.fushi_asr_onnx_ffi.description.resolved-ref;
  gitPatchUrl = pubspecLock.packages.fushi_asr_onnx_ffi.description.url;
  gitPatch = {
    dirName = "fushi-subtitles-${gitPatchSha}";
    url = gitPatchUrl;
    path = "${src}/ci/patches/git/${gitPatch.dirName}";
  };

  # Git dependency identity is the resolved commit encoded in the patch directory.
  gitPatchOverlay =
    patches:
    { src, ... }:
    assert lib.assertMsg (src.gitRepoUrl == patches.url) ''
      ci-patches/${patches.dirName} targets ${patches.url}, but the lock resolves ${src.gitRepoUrl}
    '';
    src.overrideAttrs (prev: {
      buildCommand = (prev.buildCommand or "") + ''
        cp -r ${patches.path}/. "$out"/
      '';
    });

  # libwebrtc version and hashes for the locked flutter_webrtc; update.sh syncs
  # them from upstream's libwebrtc_version.ini.
  webrtcBuilder =
    { version, src, ... }:
    let
      info = {
        version = "libwebrtc.m150.7871.02";
        hashes = {
          linux-x64 = "sha256-0C+nRrTOlmERYMivgG/P/rQYwcr1Wc5c1gm+meHjpTc=";
          linux-arm64 = "sha256-/mcjuTufEVFFrhJz30yy4MxpDxM0l9jOwz3Tchk+fXM=";
        };
      };
      arch =
        {
          x86_64-linux = "linux-x64";
          aarch64-linux = "linux-arm64";
        }
        .${stdenv.hostPlatform.system} or (throw ''
          flutter_webrtc is not supported on ${stdenv.hostPlatform.system}.
        '');
      libwebrtc = applyPatches {
        pname = "libwebrtc";
        inherit version;
        src = fetchzip {
          inherit version;
          url = "https://github.com/webrtc-sdk/libwebrtc/releases/download/${info.version}/libwebrtc-${arch}-release.zip";
          hash = info.hashes.${arch};
        };
        postPatch = ''
          patchelf lib/libwebrtc.so --add-rpath ${
            lib.makeLibraryPath [
              libdrm
              libgbm
            ]
          }
        '';
      };
    in
    stdenvNoCC.mkDerivation (finalAttrs: {
      pname = "flutter_webrtc";
      inherit version src;
      passthru = src.passthru // {
        inherit libwebrtc;
      };
      propagatedBuildInputs = [ pulseaudio.dev ];
      postPatch = ''
        substituteInPlace third_party/CMakeLists.txt \
          --replace-fail "\''${LIBWEBRTC_THIRD_PARTY_DIR}/downloads/\''${LIBWEBRTC_ASSET}.zip" ${finalAttrs.passthru.libwebrtc}
        ln -s ${finalAttrs.passthru.libwebrtc} third_party/libwebrtc
      '';
      installPhase = ''
        runHook preInstall
        cp -r ./ -T "$out/"
        runHook postInstall
      '';
      meta.platforms = lib.platforms.linux;
    });

  wpePatch = ./wpe-inappwebview-linux.patch;

  # hooks_runner drops IMPELLERC and Platform.resolvedExecutable points at
  # unwrapped dart without bin/cache; set the path in-process for findImpellerC().
  hookBuildDart = writeTextDir "hook_build.dart" ''
    import 'dart:ffi';
    import 'dart:io';

    import 'package:ffi/ffi.dart';
    import 'package:flutter_gpu_shaders/build.dart';
    import 'package:hooks/hooks.dart';

    Future<void> main(List<String> args) async {
      final impellerc =
          '${flutter.sdk}/bin/cache/artifacts/engine/linux-x64/impellerc';
      final setenv = DynamicLibrary.process().lookupFunction<
        Int32 Function(Pointer<Char>, Pointer<Char>, Int32),
        int Function(Pointer<Char>, Pointer<Char>, int)>('setenv');
      final name = 'IMPELLERC'.toNativeUtf8();
      final value = impellerc.toNativeUtf8();
      setenv(name.cast<Char>(), value.cast<Char>(), 1);

      await build(args, (BuildInput input, BuildOutputBuilder output) async {
        await buildShaderBundleJson(
          buildInput: input,
          buildOutput: output,
          manifestFileName: 'shaders/diorama.shaderbundle.json',
        );
      });
    }
  '';

  # flutter_inappwebview_linux's FetchContent downloads nlohmann/json; use a prefetched copy.
  nlohmannJsonSrc = runCommand "nlohmann-json-3.11.3" { } ''
    mkdir -p $out
    tar xf ${
      fetchurl {
        url = "https://github.com/nlohmann/json/releases/download/v3.11.3/json.tar.xz";
        hash = "sha256-1sZaymse1o56GC9HVyV7EHrkAwMnYO1u8SHJ1V6BdX0=";
      }
    } -C $out --strip-components=1
  '';
  onnxRuntimeNupkg = fetchurl {
    url = "https://api.nuget.org/v3-flatcontainer/microsoft.ml.onnxruntime/1.22.0/microsoft.ml.onnxruntime.1.22.0.nupkg";
    hash = "sha256-1XHmOiMpuqy3E/RB5lrXUoTeNU224axDX+S+u7QXmGo=";
  };
  onnxRuntimeExtractDir =
    runCommand "onnxruntime-1.22.0-linux-x64" { nativeBuildInputs = [ unzip ]; }
      ''
        mkdir -p $out/include $out/lib
        unzip -q ${onnxRuntimeNupkg} -d unpack
        cp unpack/build/native/include/*.h $out/include/
        cp unpack/runtimes/linux-x64/native/libonnxruntime.so $out/lib/libonnxruntime.so
        ln -s libonnxruntime.so $out/lib/libonnxruntime.so.1
      '';
  flutterOnnxruntimePatch = runCommand "flutter-onnxruntime-offline" { } ''
    mkdir -p $out/linux
    cp -r ${src}/third_party/flutter_onnxruntime/. $out/
    sed -i 's|set(ONNXRUNTIME_EXTRACT_DIR .*)|set(ONNXRUNTIME_EXTRACT_DIR "${onnxRuntimeExtractDir}")|' $out/linux/CMakeLists.txt
  '';
  # Must be included after project() for FETCHCONTENT_FULLY_DISCONNECTED to apply;
  # a toolchain file is read before project().
  offlineCmakePatch = runCommand "fushi-offline-cmake" { } ''
    mkdir -p $out
    cp -r ${src}/fushi/linux/flutter/generated_plugins.cmake $out/generated_plugins.cmake
    chmod u+w $out/generated_plugins.cmake
    sed -i '1i set(FETCHCONTENT_SOURCE_DIR_NLOHMANN_JSON "${nlohmannJsonSrc}")\nset(FETCHCONTENT_FULLY_DISCONNECTED ON)' $out/generated_plugins.cmake
  '';

  slangSource = runCommand "pub-slang-3.17.0" { } ''
    mkdir -p $out
    tar xf ${
      fetchurl {
        url = "https://pub.dev/packages/slang/versions/3.17.0.tar.gz";
        hash = "sha256-BURvgfOxcmGgVHI80JU3zGbkXumIS49zfgVy+OXe1Rc=";
      }
    } -C $out
  '';

  gluegenJar = fetchurl {
    url = "https://github.com/hajisensai/Fushi/releases/download/vendored-binaries/3620c18536a8671f-gluegen-rt-2.5.0.jar";
    hash = "sha256-NiDBhTaoZx/LHFlddEjp0xImuCQRevakxtRcZX9Nq+M=";
  };
  joglJar = fetchurl {
    url = "https://github.com/hajisensai/Fushi/releases/download/vendored-binaries/245717cceabca264-jogl-all-2.5.0.jar";
    hash = "sha256-JFcXzOq8omSiEKiZ+IOdR70Sf1D4CJLq0id92Jy80wE=";
  };

  rustCrate =
    crate:
    rustPlatform.buildRustPackage (finalAttrs: {
      pname = "fushi-${crate}";
      version = "0.1.0";
      inherit src;
      sourceRoot = "source";
      cargoRoot = "native/${crate}";
      buildAndTestSubdir = finalAttrs.cargoRoot;
      cargoLock = {
        lockFile = ./. + "/Cargo.${crate}.lock";
      }
      // lib.optionalAttrs (crate == "fushi_compute") {
        outputHashes = {
          "rav1d-1.1.0" = "sha256-z4HzxdfBmtZcT49oa587FpIVGPwPORETkcYc+zjGEkI=";
          "fushi_asr_cue_post-0.1.0" = "sha256-3ZrfBihGXAQxjK8xd8gkUudA0w/EVI9yHMN2yRLf0gk=";
        };
      };
      nativeBuildInputs = [
        pkg-config
      ];
      buildInputs = [
        openssl
        sqlite
        zstd
      ];
      # Upstream tests need network fixtures and native build tools unavailable in the sandbox.
      doCheck = false;
      meta.platforms = [ "x86_64-linux" ];
    });

  rustLibs = builtins.listToAttrs (
    map
      (crate: {
        name = crate;
        value = rustCrate crate;
      })
      [
        "fushi_compute"
        "fushi_fsrs"
        "fushi_web_core"
        "fushi_rwkv"
        "fushi_music"
        "fushi_corpus"
      ]
  );

  runtimeLibs = [
    glib
    gtk3
    gdk-pixbuf
    atk
    cairo
    pango
    fontconfig
    gst_all_1.gstreamer
    gst_all_1.gst-plugins-base
    gst_all_1.gst-plugins-bad
    wayland
    libdrm
    libgbm
    mesa
    libsecret
    libsoup_3
    libpulseaudio
    libepoxy
    keybinder3
    json-glib
    libXi
    libX11
    libXcomposite
    libXdamage
    libXext
    libXfixes
    libXrandr
    libXtst
    webkitgtk_4_1
    libwpe
    libwpe-fdo
    wpewebkit
    libxkbcommon
    orc
    libass
    mpv-unwrapped
    stdenv.cc.cc.lib
  ];

  # Host driver paths are NixOS-specific; elsewhere the checks are false and
  # the EGL vendor defaults apply.
  nvidiaIcd = "${addDriverRunpath.driverLink}/share/vulkan/icd.d/nvidia_icd.json";
  driverLib = "${addDriverRunpath.driverLink}/lib";
  # Host EGL vendors (NVIDIA + Mesa); patched wpewebkit binds /dev/nvidia*
  # into the WebProcess sandbox.
  gpuSetup = ''
    export __EGL_VENDOR_LIBRARY_DIRS="${addDriverRunpath.driverLink}/share/glvnd/egl_vendor.d"
    if [ -e "${nvidiaIcd}" ]; then
      export VK_ICD_FILENAMES="${nvidiaIcd}"
      export LD_LIBRARY_PATH="${driverLib}''${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
      # WPE's headless GBM/EGL cannot import NVIDIA DMA-BUF buffers, leaving the
      # web view blank; Mesa falls back to surfaceless/SHM while libEGL_nvidia
      # ignores this variable, keeping Flutter and mpv on the GPU.
      export LIBGL_ALWAYS_SOFTWARE=1
    fi
  '';

  wrapperCommonArgs = [
    "--prefix"
    "LD_LIBRARY_PATH"
    ":"
    "${driverLib}"
    "--prefix"
    "LD_LIBRARY_PATH"
    ":"
    "${lib.makeLibraryPath [
      wpewebkit
      libwpe-fdo
    ]}"
    "--prefix"
    "PATH"
    ":"
    "${lib.makeBinPath [
      ffmpeg
      pulseaudio
      espeak-ng
      zenity
    ]}"
  ];
  wrapperGuiArgs = [
    "--run"
    (lib.escapeShellArg gpuSetup)
  ]
  ++ wrapperCommonArgs;

  # Upstream sets a GTK header bar via gtk_window_set_titlebar(); clear it, and
  # drop this stub from LD_PRELOAD after init so WPE children do not inherit it.
  noTitlebar = runCommand "fushi-no-titlebar" { nativeBuildInputs = [ stdenv.cc ]; } ''
    mkdir -p $out
    cat > titlebar.c <<'SRC'
    #define _GNU_SOURCE
    #include <dlfcn.h>
    #include <stdlib.h>
    #include <string.h>
    __attribute__((constructor))
    static void fushi_no_titlebar_init(void) {
      const char *preload = getenv("LD_PRELOAD");
      if (!preload)
        return;
      size_t cap = strlen(preload) + 1;
      char *kept = calloc(1, cap);
      if (!kept)
        return;
      char *copy = strdup(preload);
      if (!copy) {
        free(kept);
        return;
      }
      size_t used = 0;
      for (char *entry = strtok(copy, ":"); entry; entry = strtok(NULL, ":")) {
        if (strstr(entry, "libnotitlebar.so"))
          continue;
        size_t len = strlen(entry);
        if (used) {
          kept[used++] = ':';
        }
        memcpy(kept + used, entry, len);
        used += len;
      }
      kept[used] = '\0';
      if (used)
        setenv("LD_PRELOAD", kept, 1);
      else
        unsetenv("LD_PRELOAD");
      free(kept);
      free(copy);
    }
    typedef void (*set_titlebar_fn)(void *, void *);
    void gtk_window_set_titlebar(void *window, void *titlebar) {
      (void)titlebar;
      set_titlebar_fn real =
          (set_titlebar_fn)dlsym(RTLD_NEXT, "gtk_window_set_titlebar");
      if (real)
        real(window, 0);
    }
    SRC
    $CC -shared -fPIC -O2 -o $out/libnotitlebar.so titlebar.c -ldl
  '';
in
flutter.buildFlutterApplication (finalAttrs: {
  inherit pname version src;

  dontUseCmakeConfigure = true;

  passthru.updateScript = ./update.sh;

  inherit pubspecLock gitHashes;
  customSourceBuilders = {
    flutter_webrtc = webrtcBuilder;
    media_kit =
      { version, src, ... }:
      assert lib.assertMsg (mediaKitPatch.version == version) ''
        ci-patches/${mediaKitPatch.dirName} targets ${mediaKitPatch.version}, but the lock resolves ${version}
      '';
      src.overrideAttrs (prev: {
        buildCommand = (prev.buildCommand or "") + ''
          pushd "$out/${src.passthru.packageRoot}"
          substituteInPlace lib/src/player/native/core/native_library.dart \
            --replace-fail "Platform.environment['LIBMPV_LIBRARY_PATH']" '"${lib.getLib mpv-unwrapped}/lib/libmpv.so"'
          popd
          cp -r ${mediaKitPatch.path}/. "$out/${src.passthru.packageRoot}"/
        '';
      });
    archive = patchOverlay (hostedPatch "archive-3.6.1");
    dartssh2 = patchOverlay (hostedPatch "dartssh2-2.11.0");
    gamepads_linux = patchOverlay (hostedPatch "gamepads_linux-0.1.2");
    pdfrx_engine = patchOverlay (hostedPatch "pdfrx_engine-0.4.4");
    file_picker = patchOverlay (hostedPatch "file_picker-8.3.7");
    fushi_asr_onnx_ffi = gitPatchOverlay gitPatch;
  };

  nativeBuildInputs = [
    copyDesktopItems
    jq
    makeWrapper
    patch
    patchelf
    python3
    unzip
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [ cmake ];

  buildInputs = runtimeLibs ++ [
    fontconfig
    glib.dev
    json-glib
    libunwind
    libXi
    libX11
    libxkbcommon.dev
    sqlite
  ];

  desktopItems = [
    (makeDesktopItem {
      name = "fushi";
      desktopName = "Fushi";
      genericName = "Japanese Reader";
      comment = "Read, watch and mine Japanese";
      exec = "fushi %U";
      icon = "fushi";
      terminal = false;
      categories = [
        "Education"
        "Languages"
      ];
      mimeTypes = [
        "x-scheme-handler/fushi"
        "application/epub+zip"
      ];
      # The Flutter window class is compiled into the upstream binary.
      startupWMClass = "app.fushi.reader";
    })
  ];

  postPatch = ''
    patch -p1 -i ${wpePatch}


    # Flutter's generated_plugins.cmake is included before plugin FetchContent.
    chmod -R u+w fushi/linux/flutter
    cp ${offlineCmakePatch}/generated_plugins.cmake fushi/linux/flutter/generated_plugins.cmake

    # Replace NuGet-downloading flutter_onnxruntime with the prefetched copy.
    chmod -R u+w third_party/flutter_onnxruntime
    rm -rf third_party/flutter_onnxruntime
    cp -r ${flutterOnnxruntimePatch} third_party/flutter_onnxruntime

    for stub in \
      fushi/lib/src/sync/google_oauth_secret \
      fushi/lib/src/utils/misc/log_upload_secret \
      fushi/lib/src/media/video/dandanplay_secret \
      fushi/lib/src/media/video/scraper/tmdb_default_key; do
      cp "$stub.example.dart" "$stub.dart"
    done

    chmod -R u+w fushi/hook
    cp ${hookBuildDart}/hook_build.dart fushi/hook/build.dart
  '';

  preBuild = ''
    # pub2nix provides package_config.json, so `flutter build --no-pub` never
    # writes .flutter-plugins-dependencies; generate it for offline plugin links.
    python3 - <<'PY'
    import json
    from pathlib import Path
    from urllib.parse import unquote, urlparse

    cfg = json.load(open('.dart_tool/package_config.json'))
    roots = {p['name']: Path(unquote(urlparse(p['rootUri']).path)) for p in cfg['packages']}
    roots.setdefault('fushi', Path('fushi').resolve())
    roots['flutter_onnxruntime'] = Path('third_party/flutter_onnxruntime').resolve()
    plugins = []
    for name in Path('fushi/linux/flutter/generated_plugins.cmake').read_text().split('FLUTTER_PLUGIN_LIST')[1].split(')')[0].split():
        plugins.append({'name': name, 'path': str(roots[name].resolve())})
    Path('fushi/.flutter-plugins-dependencies').write_text(json.dumps({'plugins': {'linux': plugins}}))
    PY

    # Upstream's gen_i18n.dart runs `dart run slang`, which hits pub.dev.
    (cd fushi && dart --packages=../.dart_tool/package_config.json \
      ${slangSource}/bin/slang.dart && dart format lib/i18n/strings.g.dart)

    # Vendored jars needed when FUSHI_VENDORED_GROUPS=mihon.
    install -Dm644 ${gluegenJar} \
      third_party/jogamp/org/jogamp/gluegen/gluegen-rt/2.5.0/gluegen-rt-2.5.0.jar
    install -Dm644 ${joglJar} \
      third_party/jogamp/org/jogamp/jogl/jogl-all/2.5.0/jogl-all-2.5.0.jar

    # Native Rust cdylibs expected by fushi/linux/CMakeLists.txt.
    ${lib.concatStringsSep "\n" (
      lib.mapAttrsToList (crate: drv: ''
        install -Dm755 ${drv}/lib/lib${crate}.so \
          native/${crate}/prebuilt/linux-x64/lib${crate}.so
      '') rustLibs
    )}

    export FUSHI_VENDORED_GROUPS=mihon
    export FUSHI_RELEASE_NATIVE=1
    # gtk+-3.0.pc lists gio-unix-2.0 only in Requires.private, so pkg-config
    # omits its headers for lookup_card.
    export CXXFLAGS="''${CXXFLAGS:-} -I${lib.getDev glib}/include/gio-unix-2.0"
  '';

  buildPhase = ''
    runHook preBuild
    (cd fushi && flutter build linux --release --no-pub \
      --build-name "${finalAttrs.version}" \
      --dart-define="FUSHI_BUILD_VERSION=${finalAttrs.version}" \
      --build-number ${toString buildNumber})
    dart compile exe packages/fushi_cli/bin/fushi_cli.dart \
      -o fushi/build/linux/x64/release/bundle/fushi_cli
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p $out/share/fushi
    cp -a fushi/build/linux/x64/release/bundle/. $out/share/fushi/


    # Strip /build RPATHs from every ELF (including .so plugins) for auditTmpdir.
    find "$out/share/fushi" -type f -print0 \
      | xargs -0 -r -n1 sh -c '
        rp=$(patchelf --print-rpath "$1" 2>/dev/null) || exit 0
        case "$rp" in
          *"/build"*)
            patchelf --set-rpath "$(printf "%s" "$rp" | sed -E "s|:?/build[^:]*||g")" "$1"
            ;;
        esac
      ' _

    install -Dm644 ${license} $out/share/licenses/fushi/LICENSE
    install -Dm644 ${additionalTerms} $out/share/licenses/fushi/ADDITIONAL_TERMS.md
    mkdir -p $out/bin
    makeShellWrapper $out/share/fushi/fushi $out/bin/fushi \
      ${lib.concatStringsSep " " wrapperGuiArgs} \
      --prefix LD_PRELOAD : ${noTitlebar}/libnotitlebar.so
    makeShellWrapper $out/share/fushi/fushi_cli $out/bin/fushi-cli \
      ${lib.concatStringsSep " " wrapperCommonArgs}
    # buildFlutterApplication declares a "debug" output for split-debug-info.
    mkdir -p "$debug"
    runHook postInstall
  '';

  meta = {
    description = "Read, watch and mine Japanese";
    homepage = "https://github.com/hajisensai/Fushi";
    # Upstream adds GPLv3 section 7 terms; bundled crates include
    # AGPL-3.0-or-later and MPL-2.0.
    license = with lib.licenses; [
      gpl3Only
      agpl3Only
      mpl20
    ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "fushi";
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    maintainers = [ lib.maintainers.lonerOrz ];
  };
})
