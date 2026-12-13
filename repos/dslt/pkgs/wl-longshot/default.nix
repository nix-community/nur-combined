{
  lib,
  rustPlatform,
  makeWrapper,
  grim,
  slurp,
  wl-clipboard,
  satty,
  xdg-utils,
  fuzzel,
  coreutils,
  gnugrep,
  gnused,
  sources,
}:

let
  runtimeTools = [
    grim
    slurp
    wl-clipboard
    satty
    xdg-utils
    fuzzel
    coreutils
    gnugrep
    gnused
  ];
in
rustPlatform.buildRustPackage {
  pname = "wl-longshot";
  # Upstream publishes neither tags nor releases; nvfetcher tracks the branch
  # tip and exposes its UTC commit date.
  version = "0-unstable-${sources.wl-longshot.date}";

  src = sources.wl-longshot.src;

  # The lock file is extracted from the fetched revision and its git
  # dependencies are re-hashed by nvfetcher, so it cannot go stale.
  cargoLock = sources.wl-longshot.cargoLock."Cargo.lock";

  nativeBuildInputs = [ makeWrapper ];

  postInstall = ''
    install -Dm755 wl-longshot-menu $out/bin/wl-longshot-menu

    wrapProgram "$out/bin/wl-longshot" \
      --prefix PATH : ${lib.makeBinPath runtimeTools}

    # The menu wrapper otherwise looks the Rust binary up on PATH; pin the one
    # from this output while still letting the user override it.
    wrapProgram "$out/bin/wl-longshot-menu" \
      --prefix PATH : ${lib.makeBinPath runtimeTools} \
      --set-default WL_LONGSHOT_BIN "$out/bin/wl-longshot"
  '';

  meta = {
    description = "Scrolling screenshot tool for Wayland compositors";
    homepage = "https://github.com/SHORiN-KiWATA/wl-longshot";
    license = lib.licenses.mit;
    mainProgram = "wl-longshot";
    platforms = lib.platforms.linux;
  };
}
