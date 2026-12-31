{
  lib,
  stdenv,
  stdenvNoCC,
  unzip,
  autoPatchelfHook,
  glibc,
  sources,
}: let
  source = sources.${stdenv.hostPlatform.system} or (throw "Unsupported system: ${stdenv.hostPlatform.system}");
  onLinux = lib.optionals stdenv.hostPlatform.isLinux;
in
  stdenvNoCC.mkDerivation {
    pname = "coderabbit";
    inherit (source) version src;

    dontUnpack = true;
    # Bun stores the application in ELF sections that stripping would remove.
    dontStrip = true;
    nativeBuildInputs = [unzip] ++ onLinux [autoPatchelfHook];
    buildInputs = onLinux [glibc];

    installPhase = ''
      runHook preInstall
      install -d $out/bin
      unzip -q $src -d $out/bin
      ln -s coderabbit $out/bin/cr
      runHook postInstall
    '';

    passthru = {inherit sources;};
    meta = {
      description = "CodeRabbit AI code-review CLI";
      homepage = "https://www.coderabbit.ai/cli";
      license = lib.licenses.unfreeRedistributable;
      mainProgram = "coderabbit";
      maintainers = [lib.maintainers.attila];
      platforms = builtins.attrNames sources;
      sourceProvenance = [lib.sourceTypes.binaryNativeCode];
    };
  }
