{
  fetchurl,
  lib,
  nix-update-script,
  stdenvNoCC,
  versionCheckHook,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "opengrep";
  version = "2.1.0";

  # since 2.0.0 opengrep is a single binary, statically linked on linux
  src =
    let
      sources = {
        x86_64-linux = fetchurl {
          url = "https://github.com/opengrep/opengrep/releases/download/v${finalAttrs.version}/opengrep_linux_x86";
          hash = "sha256-1qaKhMAaPY7pM/YIR97PG00P13kaJoM7MrlZIrryiXQ=";
        };
        aarch64-linux = fetchurl {
          url = "https://github.com/opengrep/opengrep/releases/download/v${finalAttrs.version}/opengrep_linux_aarch64";
          hash = "sha256-Or/IfWbyCO/RQ6G0CNSJr5NM6n2ZaKsfN9ygAfmIYJI=";
        };
        aarch64-darwin = fetchurl {
          url = "https://github.com/opengrep/opengrep/releases/download/v${finalAttrs.version}/opengrep_osx_arm64";
          hash = "sha256-C+tgEhw/FwLAruNMCnygJZmQLxZnb1TkqV8xeDjxm90=";
        };
      };
    in
    sources.${stdenvNoCC.hostPlatform.system}
      or (throw "unsupported system: ${stdenvNoCC.hostPlatform.system}");

  dontUnpack = true;

  installPhase = ''
    runHook preInstall
    install -m755 -D $src $out/bin/opengrep
    runHook postInstall
  '';

  doInstallCheck = true;
  nativeInstallCheckInputs = [ versionCheckHook ];

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--commit"
      finalAttrs.pname
    ];
  };

  meta = {
    homepage = "https://github.com/opengrep/opengrep";
    mainProgram = "opengrep";
    changelog = "https://github.com/opengrep/opengrep/releases/tag/v${finalAttrs.version}";
    description = "Static code analysis engine to find security issues in code";
    license = lib.licenses.lgpl21Plus;
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
      "aarch64-darwin"
    ];
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
  };
})
