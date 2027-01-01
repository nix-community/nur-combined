{
  autoPatchelfHook,
  fetchurl,
  installShellFiles,
  lib,
  nix-update-script,
  stdenv,
  stdenvNoCC,
  testers,
  versionCheckHook,
}:

stdenvNoCC.mkDerivation (finalAttrs: {
  __structuredAttrs = true;

  pname = "lore-bin";
  version = "0.16.0";

  src = fetchurl {
    url = "https://github.com/EpicGames/lore/releases/download/v${finalAttrs.version}/lore-v${finalAttrs.version}-x86_64-unknown-linux-gnu.tar.gz";
    hash = "sha256-8HNAsGMktYPhMCgKDaD348PXjtG0jJRKsQ0otSJ06wQ=";
  };

  serverSrc = fetchurl {
    url = "https://github.com/EpicGames/lore/releases/download/v${finalAttrs.version}/loreserver-v${finalAttrs.version}-x86_64-unknown-linux-gnu.tar.gz";
    hash = "sha256-Mm8gREgHNrcq0zgeb84gyAZoTGcmrrlGNeVWXt2hoKQ=";
  };

  outputs = [
    "out"
    "server"
  ];

  sourceRoot = ".";
  strictDeps = true;
  dontBuild = true;

  nativeBuildInputs = [
    autoPatchelfHook
    installShellFiles
  ];
  buildInputs = [ stdenv.cc.cc.lib ];

  postUnpack = ''
    mkdir server
    tar -xzf "$serverSrc" -C server
  '';

  installPhase = ''
    runHook preInstall

    install -Dm755 lore "$out/bin/lore"
    install -Dm755 server/loreserver "$server/bin/loreserver"
    install -Dm644 -t "$out/share/licenses/lore" LICENSE.txt THIRD-PARTY-NOTICES.txt
    install -Dm644 -t "$server/share/licenses/loreserver" server/{LICENSE,THIRD-PARTY-NOTICES}.txt

    runHook postInstall
  '';

  preFixup = lib.optionalString (stdenv.buildPlatform.canExecute stdenv.hostPlatform) ''
    # Generate completions after autoPatchelfHook fixes the interpreter.
    postFixupHooks+=(installCompletions)
    installCompletions() {
      for shell in bash fish zsh; do
        "$out/bin/lore" -P --non-interactive completions "$shell" > "$TMPDIR/lore.$shell"
        installShellCompletion --cmd lore --"$shell" "$TMPDIR/lore.$shell"
      done
    }
  '';

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;
  postInstallCheck = ''
    versionCheckProgram="$server/bin/loreserver" versionCheckHook
  '';

  passthru = {
    updateScript = nix-update-script {
      extraArgs = [
        "--use-github-releases"
        "--custom-dep"
        "serverSrc"
      ];
    };
    tests.loreserver = testers.runNixOSTest (import ./test.nix finalAttrs.finalPackage);
  };

  meta = {
    description = "Next-generation, open source version control system";
    homepage = "https://lore.org";
    changelog = "https://github.com/EpicGames/lore/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ merrkry ];
    mainProgram = "lore";
    platforms = [ "x86_64-linux" ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
