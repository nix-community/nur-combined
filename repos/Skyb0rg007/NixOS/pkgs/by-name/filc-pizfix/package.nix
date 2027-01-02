{
  lib,
  fetchFromGitHub,
  fetchurl,
  stdenvNoCC,
  linuxHeaders,
  glibc,
  nix-update-script,
  patchelf,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "filc-pizfix";
  version = "0.687";
  __structuredAttrs = true;
  strictDeps = true;

  src = fetchurl {
    url = "https://github.com/pizlonator/fil-c/releases/download/v${finalAttrs.version}/filc-${finalAttrs.version}-linux-x86_64.tar.xz";
    hash = "sha256-qrU4QB94pHqyYe55r+2Ma5nh1ISOJjrhWadbA8EojaE=";
  };

  nativeBuildInputs = [ patchelf ];

  installPhase = ''
    runHook preInstall

    mkdir -p $out
    mv ./build ./pizfix $out

    mkdir $out/pizfix/os-include
    ln -s ${linuxHeaders} $out/pizfix/os-include/linux
    ln -s ${glibc.dev}/include/asm $out/pizfix/os-include/asm
    ln -s ${glibc.dev}/include/asm-generic $out/pizfix/os-include/asm-generic

    ln -s build/bin $out/bin

    runHook postInstall
  '';

  # filcc runs sarcasm to assemble .s files. Its interpreter, minilute, is
  # linked with paths relative to the working directory.
  postFixup = ''
    patchelf \
      --set-interpreter $out/pizfix/lib/ld-fil1-x86_64.so \
      --set-rpath $out/pizfix/lib \
      $out/pizfix/bin/minilute
    substituteInPlace $out/pizfix/bin/sarcasm \
      --replace-fail '#!/fil-c/pizfix/bin/minilute' "#!$out/pizfix/bin/minilute"
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck

    $out/pizfix/bin/sarcasm --version

    runHook postInstallCheck
  '';

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Fil-C toolchain (Pizfix)";
    longDescription = ''
      Fil-C is a memory-safe implementation of C and C++.

      This derivation packages the Pizfix distribution, which contains the
      filcc and fil++ compilers and required libraries and headers.
    '';
    homepage = "https://fil-c.org/pizfix";
    downloadPage = "https://github.com/pizlonator/fil-c/releases/tag/v${finalAttrs.version}";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
    badPlatforms = [
      "aarch64-linux"
    ];
    sourceProvenance = [
      lib.sourceTypes.binaryNativeCode
    ];
    license =
      with lib.licenses;
      AND [
        # compiler
        (WITH asl20 llvm-exception)
        # libpas
        (AND [
          bsd2 # the library
          bsd3 # setproctitle
        ])
      ];
    mainProgram = "filcc";
    maintainers = [ lib.maintainers.skyesoss ];
  };

})
