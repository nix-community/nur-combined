{
  lib,
  stdenvNoCC,
  makeBinaryWrapper,
  coreutils,
  inhale-launcher,
  kiblandnup,
  gameDump ? "${kiblandnup}/KirbySwitch2.nup",
}:

stdenvNoCC.mkDerivation {
  pname = "inhale";
  inherit (inhale-launcher) version src;

  nativeBuildInputs = [
    inhale-launcher
    makeBinaryWrapper
  ];

  strictDeps = true;
  dontConfigure = true;
  # Keep the native executable's segment layout and its link-time RUNPATH.
  dontPatchELF = true;
  dontStrip = true;

  buildPhase = ''
    runHook preBuild
    export RX_MARCH=x86-64-v3
    export XDG_CACHE_HOME="$TMPDIR/cache"
    inhale-builder dev build \
      --game ${lib.escapeShellArg gameDump} \
      --out "$TMPDIR/game" --work "$TMPDIR/work" --store "$TMPDIR/store" \
      --jobs "$NIX_BUILD_CORES" --no-prepare-shaders --output text
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/bin" "$out/share"
    mv "$TMPDIR/game" "$out/share/inhale"
    install -Dm755 ${./launch.sh} "$out/bin/inhale"
    substituteInPlace "$out/bin/inhale" --replace-fail '@game@' "$out/share/inhale"
    wrapProgram "$out/bin/inhale" \
      --prefix PATH : "${
        lib.makeBinPath [
          coreutils
          inhale-launcher
        ]
      }" \
      --prefix LD_LIBRARY_PATH : "${inhale-launcher.runtimeLibPath}"
    runHook postInstall
  '';

  passthru = { inherit (inhale-launcher) updateScript; };

  meta = inhale-launcher.meta // {
    description = "Native recompilation of Kirby and the Forgotten Land (Switch 2)";
    mainProgram = "inhale";
  };
}
