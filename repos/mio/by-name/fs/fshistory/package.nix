{
  lib,
  stdenv,
  fetchFromGitHub,
  SDL2,
}:

stdenv.mkDerivation {
  pname = "fshistory";
  version = "0-unstable-2025-06-28";

  src = fetchFromGitHub {
    owner = "s-macke";
    repo = "FSHistory";
    rev = "7dc1ac37b8ea49d7370590fbb4225db01a8bcfec";
    hash = "sha256-ltd03nVzScp+XRoUFL2EsAiW62BmyUV8tPIthtbt25A=";
  };

  patches = [ ./support-360k-floppies.patch ];

  buildInputs = [ SDL2 ];

  # The default `all` target also decompresses Microsoft Flight Simulator disk
  # images. Build only the MIT licensed emulator source; the game data is
  # explicitly outside the upstream software license.
  dontConfigure = true;
  makeFlags = [ "CC=${stdenv.cc.targetPrefix}cc" ];
  buildPhase = ''
    runHook preBuild
    make fshistory $makeFlags
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    install -Dm755 fshistory "$out/libexec/fshistory"
    mkdir -p "$out/bin"
    cat > "$out/bin/fshistory" <<'EOF_SCRIPT'
    #!${stdenv.shell}
    data_dir="''${FSHISTORY_DATA_DIR:-''${XDG_DATA_HOME:-$HOME/.local/share}/fshistory}"
    if [ ! -f "$data_dir/data/fs4.fs" ]; then
      echo "FSHistory needs $data_dir/data/fs4.fs (the native upstream entry point boots version 4)." >&2
      echo "Provide the Flight Simulator data files separately and set FSHISTORY_DATA_DIR if needed." >&2
      exit 1
    fi
    cd "$data_dir"
    exec "${placeholder "out"}/libexec/fshistory" "$@"
    EOF_SCRIPT
    chmod +x "$out/bin/fshistory"

    runHook postInstall
  '';

  meta = {
    description = "Native SDL2 FSHistory build, currently configured to boot Microsoft Flight Simulator 4";
    homepage = "https://github.com/s-macke/FSHistory";
    license = lib.licenses.mit;
    mainProgram = "fshistory";
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
  };
}
