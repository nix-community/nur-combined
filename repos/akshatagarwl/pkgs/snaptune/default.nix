/**
  SnapTune (https://getsnaptune.com, AGPL-3.0): real-time pitch correction
  (autotune) for vocals, as a VST3 and Audio Unit plugin and a standalone app.

  Built from source against the JUCE release upstream pins. Release builds ping
  getsnaptune.com for usage counts, check for updates and keep a feedback store;
  one flag, SNAPTUNE_TELEMETRY, turns all three off, and this build sets it to 0
  while keeping the release's name and plugin ID, so saved sessions still open.
*/
{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  ninja,
  pkg-config,
  autoPatchelfHook,
  alsa-lib,
  curl,
  freetype,
  fontconfig,
  libx11,
  libxcomposite,
  libxcursor,
  libxext,
  libxi,
  libxinerama,
  libxrandr,
  libxrender,
  lv2,
}: let
  juce = fetchFromGitHub {
    owner = "juce-framework";
    repo = "JUCE";
    tag = "9.0.4";
    hash = "sha256-D1osHDkCw+1vfYE1mDzFoAzZJOc/IAM9pdzewT7Atb4=";
  };
in
  stdenv.mkDerivation (finalAttrs: {
    pname = "snaptune";
    version = "2.6.1";

    src = fetchFromGitHub {
      owner = "NicoFerni";
      repo = "snaptune";
      tag = "v${finalAttrs.version}";
      hash = "sha256-odY9pB8nmIitfrKQV/11Ef+T0lfp4zGC4RJwsLp1CTs=";
    };

    postPatch = ''
      substituteInPlace CMakeLists.txt \
        --replace-fail 'set(SNAPTUNE_TELEMETRY_FLAG 1)' 'set(SNAPTUNE_TELEMETRY_FLAG 0)' \
        --replace-fail 'COPY_PLUGIN_AFTER_BUILD TRUE' 'COPY_PLUGIN_AFTER_BUILD FALSE' \
        --replace-fail '"arm64;x86_64"' '"${stdenv.hostPlatform.darwinArch or ""}"'

      # A timing benchmark (under 5% of one core) that fails on busy or shared builders;
      # the other tests check the DSP's output, which does not depend on load.
      substituteInPlace tests/TestMain.cpp \
        --replace-fail 'check (studioSeconds < audioSeconds * 0.05 && liveSeconds < audioSeconds * 0.05,' 'check (true,'
    '';

    nativeBuildInputs = [cmake ninja pkg-config] ++ lib.optional stdenv.hostPlatform.isLinux autoPatchelfHook;
    buildInputs = lib.optionals stdenv.hostPlatform.isLinux [
      alsa-lib
      curl
      freetype
      fontconfig
      libx11
      libxcomposite
      libxcursor
      libxext
      libxi
      libxinerama
      libxrandr
      libxrender
      lv2
    ];

    # JUCE opens these with dlopen at run time.
    runtimeDependencies = lib.optionals stdenv.hostPlatform.isLinux [
      curl
      libx11
      libxcursor
      libxext
      libxi
      libxinerama
      libxrandr
      libxrender
    ];

    cmakeFlags = [
      (lib.cmakeFeature "SNAPTUNE_JUCE_DIR" "${juce}")
      (lib.cmakeFeature "CMAKE_BUILD_TYPE" "Release")
    ]
    # JUCE builds with -flto; GCC's LTO objects need its plugin-aware ar and ranlib in a static library.
    ++ lib.optionals stdenv.cc.isGNU [
      (lib.cmakeFeature "CMAKE_AR" "${stdenv.cc.cc}/bin/gcc-ar")
      (lib.cmakeFeature "CMAKE_RANLIB" "${stdenv.cc.cc}/bin/gcc-ranlib")
    ];

    doCheck = true;
    checkPhase = ''
      runHook preCheck
      "$(find . -type f -perm -u+x -name SnapTuneTests | head -n1)"
      runHook postCheck
    '';

    installPhase = let
      artefacts = "SnapTune_artefacts/Release";
    in
      ''
        runHook preInstall
      ''
      + (
        if stdenv.hostPlatform.isDarwin
        then ''
          mkdir -p $out/Library/Audio/Plug-Ins/VST3 $out/Library/Audio/Plug-Ins/Components $out/Applications
          cp -R ${artefacts}/VST3/SnapTune.vst3 $out/Library/Audio/Plug-Ins/VST3/
          cp -R ${artefacts}/AU/SnapTune.component $out/Library/Audio/Plug-Ins/Components/
          cp -R ${artefacts}/Standalone/SnapTune.app $out/Applications/
        ''
        else ''
          mkdir -p $out/lib/vst3 $out/lib/lv2 $out/bin
          cp -R ${artefacts}/VST3/SnapTune.vst3 $out/lib/vst3/
          cp -R ${artefacts}/LV2/SnapTune.lv2 $out/lib/lv2/
          cp ${artefacts}/Standalone/SnapTune $out/bin/
        ''
      )
      + ''
        runHook postInstall
      '';

    meta = {
      description = "Real-time pitch correction plugin for vocals (VST3, AU, LV2, standalone)";
      homepage = "https://getsnaptune.com";
      changelog = "https://github.com/NicoFerni/snaptune/releases/tag/v${finalAttrs.version}";
      license = lib.licenses.agpl3Only;
      maintainers = with lib.maintainers; [akshatagarwl];
      platforms = lib.platforms.darwin ++ lib.platforms.linux;
    };
  })
