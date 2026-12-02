{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  ninja,
  pkg-config,
  python3,
  python3Packages,
  git,
  extract-xiso,
  fetchurlAria2,
  isoFile ? fetchurlAria2 {
    url = "https://ia903104.us.archive.org/view_archive.php?archive=/19/items/dead-or-alive-xtreme-beach-volleyball-europe-en-ja-fr-de-es-it/Dead%20or%20Alive%20Xtreme%20Beach%20Volleyball%20%28Europe%29%20%28EnJaFrDeEsIt%29.zip&file=Dead%20or%20Alive%20Xtreme%20Beach%20Volleyball%20%28Europe%29%20%28En%2CJa%2CFr%2CDe%2CEs%2CIt%29.iso";
    hash = "sha256-Mb/yhUSTmbzmj8a8O1/5vD9twyfWcqr//62952YqDv8=";
  },
}:

let
  version = "0.8.1";
  capstone = python3Packages.capstone;
in
stdenv.mkDerivation {
  pname = "doaxvb-re";
  inherit version;

  src = fetchFromGitHub {
    owner = "NoRain211";
    repo = "doaxvb-re";
    tag = "v${version}";
    hash = "sha256-1RuqoviKy+ss0usJSQxUAP4RpO37IyFLD19EG6F2BvA=";
  };

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
    python3
    git
  ];

  buildInputs = [ capstone ];

  dontConfigure = true;
  dontFixup = true;

  buildPhase = ''
    runHook preBuild

    if [ -z ${lib.escapeShellArg (if isoFile == null then "" else toString isoFile)} ]; then
      echo "Set isoFile when overriding doaxvb-re, for example: doaxvb-re.override { isoFile = /path/to/game.iso; }" >&2
      exit 1
    fi

    # The upstream build writes extraction and generated code under private/.
    # Work on a writable copy because Nix source inputs are immutable.
    cp -R "$src" source
    chmod -R u+w source
    cd source

    export PYTHONPATH=${capstone}/${python3.sitePackages}
    export HOME="$TMPDIR/home"
    mkdir -p "$HOME"
    export CC=${stdenv.cc}/bin/cc
    export CXX=${stdenv.cc}/bin/c++

    python3 tools/build_game.py \
      --iso ${lib.escapeShellArg (if isoFile == null then "" else toString isoFile)} \
      --extractor ${extract-xiso}/bin/extract-xiso

    install -Dm755 private/setup-*/build/recomp_program_runner "$out/bin/doaxvb-re"
    runHook postBuild
  '';

  installPhase = "true";

  meta = {
    description = "Native DOAXVB recompilation built from a supplied Xbox ISO";
    longDescription = ''
      Recompiles Dead or Alive Xtreme Beach Volleyball from a user-supplied
      USA game ISO during the Nix build. Supply the ISO as the package argument
      `isoFile`; the resulting derivation contains the compiled game runner.
    '';
    homepage = "https://github.com/NoRain211/doaxvb-re";
    changelog = "https://github.com/NoRain211/doaxvb-re/releases/tag/v${version}";
    license = lib.licenses.gpl3Plus;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
      "x86_64-darwin"
      "aarch64-darwin"
    ];
    mainProgram = "doaxvb-re";
  };
}
