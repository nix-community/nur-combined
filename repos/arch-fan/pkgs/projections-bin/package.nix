{
  lib,
  stdenvNoCC,
  fetchurl,
  makeWrapper,
  versionCheckHook,
  gh,
  git,
}:

# Upstream's release binary is a static-pie (musl) executable: it runs on NixOS
# as is, with nothing to patch.
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "projections";
  version = "0.10.0";

  src = fetchurl {
    url = "https://github.com/githubnext/projections/releases/download/v${finalAttrs.version}/gh-projections-linux-amd64";
    hash = "sha256-WFYuAOISf3qugcGRg8p99wzcENj8eQ1BfxvLR+Mk+zM=";
  };

  dontUnpack = true;

  nativeBuildInputs = [ makeWrapper ];

  # It runs git, and gh for pull requests and CI artifacts. Suffix them so the
  # user's own come first. Headless rendering (--png) looks up a Chrome or
  # Chromium on PATH, or PROJECTIONS_BROWSER; that one is left to the user.
  installPhase = ''
    runHook preInstall

    install -Dm755 $src $out/bin/projections
    wrapProgram $out/bin/projections \
      --suffix PATH : ${
        lib.makeBinPath [
          gh
          git
        ]
      }

    runHook postInstall
  '';

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;

  meta = {
    description = "See the systems in your codebase, and how a change reshapes them, without reading code";
    homepage = "https://githubnext.com/projects/projections/";
    changelog = "https://github.com/githubnext/projections/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "projections";
  };
})
