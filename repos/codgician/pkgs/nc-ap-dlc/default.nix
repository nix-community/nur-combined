{
  lib,
  stdenv,
  fetchurl,
  libcxx,
  python3,
  squashfsTools,
  runCommandCC,
  alsa-utils,
}:

let
  # The C interface implemented by the library, from ChromeOS's audio server.
  header = fetchurl {
    name = "plugin_processor.h.base64";
    url = "https://chromium.googlesource.com/chromiumos/third_party/adhd/+/613a7db3998674ffc8c8e25b360763b8bac6c803/audio_processor/c/plugin_processor.h?format=TEXT";
    hash = "sha256-RNjkzIBi/Lw5S7kxPz01kC4CQsOAlP23vKaK1GIO6m4=";
  };
in
stdenv.mkDerivation (finalAttrs: {
  pname = "nc-ap-dlc";
  version = "2024.08.19.664710287-v2";

  # ChromeOS downloads the same image from here.
  src = fetchurl {
    url = "https://dl.google.com/dlc/prod-dlc-images/dlc-images/nc-ap-dlc/package/${finalAttrs.version}-amd64-march_x86-64/dlc.img";
    hash = "sha256-FEh2sCzZfHOs1Z2GQ0Z7/B8z69/AURXXJeF4oVBFXQ8=";
  };

  nativeBuildInputs = [
    (python3.withPackages (ps: [ ps.pyelftools ]))
    squashfsTools
  ];

  unpackPhase = ''
    runHook preUnpack
    unsquashfs -no-progress -no-xattrs -d source "$src"
    base64 -d ${header} > source/plugin_processor.h
    runHook postUnpack
  '';
  sourceRoot = "source";

  buildPhase = ''
    runHook preBuild
    library=root/libeffects.so
    chmod u+w "$library"
    patchelf --set-soname libeffects.so \
      --set-rpath ${
        lib.makeLibraryPath [
          libcxx
          stdenv.cc.cc
        ]
      } "$library"
    # Adding and removing the name leaves it in the string table for the script.
    patchelf --clear-symbol-version __vasprintf_chk --add-needed GLIBC_ABI_DT_RELR "$library"
    patchelf --remove-needed GLIBC_ABI_DT_RELR "$library"
    python3 ${./mark-relr.py} "$library"
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    install -Dm555 root/libeffects.so -t "$out/lib"
    install -Dm444 plugin_processor.h -t "$out/include"
    install -Dm444 LICENSE -t "$out/share/licenses/nc-ap-dlc"
    runHook postInstall
  '';

  # The library is finished: its run path is complete and it has no symbols to strip.
  dontPatchELF = true;
  dontStrip = true;

  passthru = {
    updateScript = ./update.sh;
    tests.keeps-speech-and-removes-noise =
      runCommandCC "nc-ap-dlc-test" { buildInputs = [ finalAttrs.finalPackage ]; }
        ''
          $CC -O2 -Wall -Wextra -Werror ${./test.c} -leffects -lm -o test
          ./test ${alsa-utils}/share/sounds/alsa/Front_Center.wav
          touch "$out"
        '';
  };

  meta = {
    description = "Noise cancellation library that ChromeOS runs on the CPU";
    homepage = "https://chromium.googlesource.com/chromiumos/third_party/adhd/+/refs/heads/main/cras-config/for_all_boards/processor/noise_cancellation.txtpb";
    license = lib.licenses.bsd3;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    maintainers = with lib.maintainers; [ codgician ];
  };
})
