{
  lib,
  stdenv,
  fetchFromGitHub,
  symlinkJoin,
  cmake,
  ninja,
  pkg-config,
  patchelf,
  gettext,
  fcitx5,
  libpulseaudio,
  pipewire,
  jsoncpp,
  curl,
  zlib,
  openssl,
  onnxruntime,
  libarchive,
  qt6Packages,
  sherpa-onnx ? null,
  nix-update-script,
  # Upstream defaults ENABLE_SHERPA_ONNX=ON. The default NUR attribute builds
  # cloud-only (option b) to keep the closure small; use the -with-sherpa
  # attribute or `.override { withSherpa = true; }` for the local backend.
  withSherpa ? false,
  withGui ? false,
}:

let
  # fcitx5-voice-input keeps both third-party trees as git submodules.
  # fetchFromGitHub archives do not contain submodule contents, so pin and fetch
  # each rev recorded by `git ls-tree HEAD third_party/...` at v0.8.0.
  silero-vad = fetchFromGitHub {
    owner = "snakers4";
    repo = "silero-vad";
    rev = "dbacf536adadf42210f37ae50fbaf75f6235b3cf";
    hash = "sha256-fYME9EJiEM0hqETh8mjbZleSKmDLPUJ+/p7u5Ykvv90=";
  };

  sherpa-onnx-src = fetchFromGitHub {
    owner = "k2-fsa";
    repo = "sherpa-onnx";
    rev = "34eba5a27220026b5981b633981c53205515067d";
    hash = "sha256-+ppTBXMMxTr1wyHz1NavH8zBMone9CZj0rtoLjy76nI=";
  };

  # ONNXRUNTIME_ROOT is only used by the fallback find_path/find_library branch;
  # pkg-config normally finds libonnxruntime.pc. Keep a merged prefix anyway so
  # the CMake path is explicit and does not depend on pkg-config discovery.
  onnxruntimeRoot = symlinkJoin {
    name = "onnxruntime-root-${onnxruntime.version}";
    paths = [
      onnxruntime
      onnxruntime.dev
    ];
  };

  dlopenRpath = lib.makeLibraryPath (
    [
      libpulseaudio
      pipewire
      onnxruntime
    ]
    ++ lib.optional withSherpa sherpa-onnx
  );

  sherpaInstallCheck = lib.optionalString withSherpa ''
    test -x "$out/lib/fcitx5/voice-input-model-installer"
    patchelf --print-rpath "$out/lib/fcitx5/voice-input-model-installer" |
      grep -Fq "${sherpa-onnx}/lib" || {
        echo "model installer is missing the sherpa-onnx RUNPATH" >&2
        exit 1
      }
  '';
in
assert !withGui || withSherpa;
assert !withSherpa || sherpa-onnx != null;
stdenv.mkDerivation (finalAttrs: {
  pname = "fcitx5-voice-input";
  version = "0.8.0";

  src = fetchFromGitHub {
    owner = "devcxl";
    repo = "fcitx5-voice-input";
    # A tag name works as `rev`, and older fetchFromGitHub releases (still used
    # by the stable branches) have no `tag` argument at all.
    rev = "v${finalAttrs.version}";
    hash = "sha256-bgpmJz0wEnzY0QgTkguWzZk8zE315/tQLOwKyYw0ys8=";
  };

  patches = [
    # Upstream derives the addon directory by making fcitx5's pkg-config libdir
    # relative to CMAKE_INSTALL_PREFIX. On Nix those are different store paths,
    # so the result escapes $out; fall back to lib/fcitx5 in that case.
    ./patches/0001-relocatable-fcitx5-addon-dir.patch
  ];

  postUnpack = ''
    mkdir -p "$sourceRoot/third_party"
    rm -rf "$sourceRoot/third_party/silero-vad" "$sourceRoot/third_party/sherpa-onnx"
    ln -s ${silero-vad} "$sourceRoot/third_party/silero-vad"
  ''
  + lib.optionalString withSherpa ''
    cp -a --no-preserve=ownership,mode ${sherpa-onnx-src} "$sourceRoot/third_party/sherpa-onnx"
    # CMake prefers the bundled submodule whenever third_party/sherpa-onnx/CMakeLists.txt
    # exists. Build against nixpkgs' sherpa-onnx instead: it is the same upstream
    # project and uses the same onnxruntime, which avoids a second ONNX Runtime
    # copy and a very long bundled build.
    rm "$sourceRoot/third_party/sherpa-onnx/CMakeLists.txt"
  ''
  + lib.optionalString (!withSherpa) ''
    ln -s ${sherpa-onnx-src} "$sourceRoot/third_party/sherpa-onnx"
  '';

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
    patchelf
    gettext
  ];

  buildInputs = [
    fcitx5
    libpulseaudio
    pipewire
    jsoncpp
    curl
    zlib
    openssl
    onnxruntime
  ]
  ++ lib.optionals withSherpa [
    sherpa-onnx
    libarchive
  ]
  ++ lib.optionals withGui [
    qt6Packages.qtbase
    qt6Packages.fcitx5-qt
  ];

  cmakeFlags = [
    "-DCMAKE_BUILD_TYPE=Release"
    "-DBUILD_TESTS=OFF"
    "-DENABLE_SHERPA_ONNX=${if withSherpa then "ON" else "OFF"}"
    "-DENABLE_MODEL_MANAGER_GUI=${if withGui then "ON" else "OFF"}"
    "-DONNXRUNTIME_ROOT=${onnxruntimeRoot}"
  ]
  ++ lib.optional withSherpa "-DSHERPA_ONNX_ROOT=${sherpa-onnx}";

  # The package ships a fcitx addon and a Qt config plugin, not standalone Qt
  # applications, so there is nothing for wrapQtAppsHook to wrap.
  dontWrapQtApps = true;

  # PulseAudio, PipeWire and (for the local backend) sherpa-onnx are loaded with
  # dlopen at runtime, so they never appear in DT_NEEDED. stdenv's RPATH
  # shrinking therefore drops their directories; add them back explicitly.
  postFixup = ''
    for so in "$out"/lib/fcitx5/*.so; do
      [ -e "$so" ] || continue
      patchelf --add-rpath "${dlopenRpath}" "$so"
    done
  ''
  + lib.optionalString withSherpa ''
    # The model installer dlopens sherpa-onnx to trial-load a downloaded model.
    patchelf --add-rpath "${lib.makeLibraryPath [ sherpa-onnx ]}" \
      "$out/lib/fcitx5/voice-input-model-installer"
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck

    test -f "$out/lib/fcitx5/voice-input-addon.so"
    test -f "$out/share/fcitx5/addon/voiceinput.conf"
    test -f "$out/share/fcitx5/inputmethod/voiceinput.conf"
    test -f "$out/share/fcitx5/voice-input/models/silero_vad.onnx"
    find "$out/share/locale" -name 'fcitx5-voice-input.mo' -print -quit | grep -q .

    for so in "$out"/lib/fcitx5/*.so; do
      rpath="$(patchelf --print-rpath "$so")"
      if printf '%s' "$rpath" | grep -q '/usr'; then
        echo "non-relocatable RUNPATH in $so: $rpath" >&2
        exit 1
      fi
      for dir in "${libpulseaudio}/lib" "${pipewire}/lib"; do
        if ! printf '%s' "$rpath" | grep -Fq "$dir"; then
          echo "missing dlopen RUNPATH $dir in $so: $rpath" >&2
          exit 1
        fi
      done
    done
    ${sherpaInstallCheck}
    runHook postInstallCheck
  '';

  passthru.updateScript = nix-update-script { };

  meta = {
    description =
      if withSherpa then
        "Fcitx5 voice input addon with cloud and local sherpa-onnx ASR backends"
      else
        "Fcitx5 voice input addon (cloud ASR backends only)";
    homepage = "https://github.com/devcxl/fcitx5-voice-input";
    license = lib.licenses.lgpl3Only;
    platforms = lib.platforms.linux;
  };
})
