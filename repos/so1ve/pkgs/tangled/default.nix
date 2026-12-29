{
  callPackage,
  lib,
  source ? callPackage ./source.nix { },
  stdenvNoCC,
  versionCheckHook,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "tangled";
  inherit (source) version src;

  strictDeps = true;

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    install -Dm755 bin/tangled "$out/bin/tangled"
    cp -r share "$out/"

    runHook postInstall
  '';

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;

  meta = {
    description = "Work with Tangled repositories, issues and pull requests from the terminal";
    homepage = "https://tangled.org/tangled.org/core";
    changelog = "https://tangled.org/tangled.org/core/tags/cli-v${finalAttrs.version}";
    license = lib.licenses.mit;
    mainProgram = "tangled";
    platforms = [
      "aarch64-linux"
      "x86_64-linux"
    ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
