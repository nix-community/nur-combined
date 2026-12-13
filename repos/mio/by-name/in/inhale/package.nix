{
  lib,
  stdenvNoCC,
  makeWrapper,
  coreutils,
  inhale-launcher,
  kiblandnup,
  gameDump ? "${kiblandnup}/KirbySwitch2.nup",
}:

stdenvNoCC.mkDerivation {
  pname = "inhale";
  inherit (inhale-launcher) version;
  src = inhale-launcher.src;

  nativeBuildInputs = [
    inhale-launcher
    makeWrapper
  ];

  strictDeps = true;
  dontConfigure = true;
  # Keep the native executable's segment layout and its link-time RUNPATH.
  dontPatchELF = true;
  dontStrip = true;

  postPatch = ''
    printf 'v%s\n' "${inhale-launcher.version}" > VERSION
    substituteInPlace host/posix/win32_posix.c \
      --replace-fail '    if (!m) {
            exe_path(path, sizeof path);' '    if (!m) {
            const char *game_dir = getenv("INHALE_GAME_DIR");
            if (game_dir && *game_dir)
                snprintf(path, sizeof path, "%s/inhale", game_dir);
            else
                exe_path(path, sizeof path);'
  '';

  buildPhase = ''
    runHook preBuild
    export RX_MARCH=x86-64-v2
    export XDG_CACHE_HOME="$TMPDIR/cache"
    inhale-python nx2/make_game.py --nup ${lib.escapeShellArg (toString gameDump)} \
      --out "$TMPDIR/game" --work "$TMPDIR/work" \
      --jobs "$NIX_BUILD_CORES" --no-prepare-shaders
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/bin" "$out/share"
    mv "$TMPDIR/game" "$out/share/inhale"
    install -m 755 ${./launch.sh} "$out/bin/inhale"
    substituteInPlace "$out/bin/inhale" --replace-fail '@game@' "$out/share/inhale"
    wrapProgram "$out/bin/inhale" \
      --prefix PATH : "${lib.makeBinPath [ coreutils ]}" \
      --prefix LD_LIBRARY_PATH : "${inhale-launcher.runtimeLibPath}"
    runHook postInstall
  '';

  passthru = { inherit (inhale-launcher) updateScript; };

  meta = inhale-launcher.meta // {
    description = "Native recompilation of Kirby and the Forgotten Land (Switch 2)";
    mainProgram = "inhale";
  };
}
