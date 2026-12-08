{ opensave }:

opensave.overrideAttrs (old: {
  pname = "opensave-patched";

  patches = (old.patches or [ ]) ++ [
    ./recomp-saves.patch
    ./downhill-revived.patch
    ./nurpkgs-games.patch
    ./offered-game-paths.patch
    ./webkit-gpu-policy.patch
    ./webkit-dmabuf-renderer.patch
    ./disable-update-check.patch
  ];

  # The upstream suite is the long-running daemon/e2e suite the base package
  # excludes. Run the scanner tests and the offered-game path regression here:
  # they exercise the added presets and the patched HTTP entry point without a
  # desktop or network access.
  doCheck = true;
  checkPhase = ''
    runHook preCheck
    go test ./internal/presets
    go test ./internal/api -run 'TestOfferedGameSuggestionUsesCurrentHomeAndCreatesFolder|TestPathUnderHomeRecognisesPeerPlatforms'
    runHook postCheck
  '';

  meta = (old.meta or { }) // {
    description = "Peer-to-peer game save sync (patched for nurpkgs games)";
    longDescription = ''
      OpenSave with save autodetection for the games and native ports packaged
      in this repository, including the static-recompilation titles and the
      GT, Source-recomp, Splatoon, Celeste, Minetest, and open-source game
      families. Presets cover deterministic per-user save roots; games whose
      build or install directory is user-selected remain available through
      OpenSave custom scan paths. It also asks WebKitGTK for its non-deprecated
      hardware-acceleration policy instead of the ON_DEMAND value that logs a
      warning on every launch. WebKitGTK's DMA-BUF renderer is left enabled
      here, because the shared-memory path composites large windows much more
      slowly; OPENSAVE_DMABUF=0 restores upstream's shared-memory default. On
      Wayland the window announces client-side decorations, so KDE Plasma does
      not draw a second title bar above the app's own.
    '';
  };
})
