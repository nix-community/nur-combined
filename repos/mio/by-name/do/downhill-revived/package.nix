{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchurl,
  fetchzip,
  fetchPypi,
  rustPlatform,
  fetchNpmDeps,
  npmHooks,
  nodejs,
  python3,
  python3Packages,
  rustc,
  cargo,
  cmake,
  ninja,
  pkg-config,
  git,
  coreutils,
  libarchive,
  makeWrapper,
  llvmPackages_23,
  simde,
  gameExecutable ? null,
  gameISO ? null,
  gtk3,
  webkitgtk_4_1,
  wrapGAppsHook3,
}:

let
  version = "0.8.13-unstable-2026-11-25";
  wabt = stdenv.mkDerivation {
    pname = "wabt";
    version = "1.0.42";
    src = fetchFromGitHub {
      owner = "WebAssembly";
      repo = "wabt";
      tag = "1.0.42";
      hash = "sha256-33XpYt42Jw2xfwBR64jVI3VYVIKD1YjND9SSI6CdkaM=";
      fetchSubmodules = true;
    };
    nativeBuildInputs = [ cmake ];
    cmakeFlags = [
      "-DBUILD_TESTS=OFF"
      "-DCMAKE_PROJECT_VERSION=1.0.42"
    ];
  };
  rabbitizer = python3Packages.buildPythonPackage {
    pname = "rabbitizer";
    version = "1.16.2";
    src = fetchPypi {
      pname = "rabbitizer";
      version = "1.16.2";
      hash = "sha256-KbYkVzu1fzKH60qI8Y5dr1YW8isZIw9sdaeuMoPN0Eg=";
    };
    format = "pyproject";
    nativeBuildInputs = [
      python3Packages.setuptools
      python3Packages.wheel
    ];
    doCheck = false;
  };
  spimdisasm = python3Packages.buildPythonPackage {
    pname = "spimdisasm";
    version = "1.42.4";
    src = fetchPypi {
      pname = "spimdisasm";
      version = "1.42.4";
      hash = "sha256-CiyNtUYVImKIt/bIbtzIRKZU35YyFXL6i441Zn4bkD8=";
    };
    format = "pyproject";
    nativeBuildInputs = [
      python3Packages.setuptools
      python3Packages.wheel
      python3Packages.twine
    ];
    propagatedBuildInputs = [ rabbitizer ];
    doCheck = false;
  };
  splat64 = python3Packages.buildPythonPackage {
    pname = "splat64";
    version = "0.50.0";
    src = fetchPypi {
      pname = "splat64";
      version = "0.50.0";
      hash = "sha256-9TvDo/7NG3oBNnUJvs51ScWOjLmEmASr2eDzD34Vywo=";
    };
    format = "pyproject";
    nativeBuildInputs = [ python3Packages.hatchling ];
    propagatedBuildInputs = with python3Packages; [
      colorama
      intervaltree
      pyyaml
      tqdm
      rabbitizer
      spimdisasm
    ];
    pythonRelaxDeps = true;
    pythonRemoveDeps = [ "pylibyaml" ];
    doCheck = false;
  };
  pythonEnv = python3.withPackages (ps: [
    splat64
    rabbitizer
    spimdisasm
    ps.pyyaml
    ps.intervaltree
  ]);
  src = fetchFromGitHub {
    owner = "skuza-oss";
    repo = "downhill-revived";
    rev = "15f0cccc4b59cda1f9e238bfd2b1737e3f113f6d";
    hash = "sha256-q1kpFcsX+K14Z8xejXBgqUQ6Nu+NFbmabZLYU4CC/Lk=";
  };
  renderCargoDeps = rustPlatform.fetchCargoVendor {
    pname = "downhill-revived-render-cargo-deps";
    inherit version src;
    cargoRoot = "port/render";
    hash = "sha256-FUCjBq+JlrZLK5NjamnactPZRcTfPePIDactNW0euJE=";
  };
  launcherCargoDeps = rustPlatform.fetchCargoVendor {
    pname = "downhill-revived-launcher-cargo-deps";
    inherit version src;
    cargoRoot = "port/launcher/src-tauri";
    hash = "sha256-pg1jPJjJiLKrysyf/e54iktEKLwoVBlShcrHalZUovI=";
  };
  sdlSource = fetchurl {
    url = "https://github.com/libsdl-org/SDL/releases/download/release-3.4.18/SDL3-3.4.18.tar.gz";
    hash = "sha256-nHXPFjMDIsIX3t0uBgnxEk8bVLhjPnY0Z7RoTQ9DNKM=";
  };
  wasiSysroot = fetchzip {
    url = "https://github.com/WebAssembly/wasi-sdk/releases/download/wasi-sdk-34/wasi-sysroot-34.0.tar.gz";
    hash = "sha256-jXzy1zmbPSIRHnhN7lkLhBRWBLZDT0JQBI5ETS6SmtE=";
    stripRoot = false;
  };
  launcherNpmDeps = fetchNpmDeps {
    inherit src;
    sourceRoot = "source/port/launcher";
    hash = "sha256-tWcFqTB2cp9yxq6ZbSiY5apI3GfjIVZ4vZY9kqO/bXI=";
  };
  target = if stdenv.hostPlatform.isDarwin then "macos-arm64" else "linux-x64";
  launcherPlatform = if stdenv.hostPlatform.isDarwin then "mac" else "linux";
  commonNativeBuildInputs = [
    cmake
    rustc
    cargo
    llvmPackages_23.llvm
    ninja
    pkg-config
    git
    coreutils
    libarchive
    makeWrapper
    nodejs
    npmHooks.npmConfigHook
    pythonEnv
    llvmPackages_23.clang
    llvmPackages_23.lld
    wabt
  ];
  cargoConfig = vendor: ''
    mkdir -p "$CARGO_HOME"
    sed 's|@vendor@|${vendor}|g' "${vendor}/.cargo/config.toml" > "$CARGO_HOME/config.toml"
    cat >> "$CARGO_HOME/config.toml" <<'CONFIG'

    [net]
    offline = true
    CONFIG
  '';
in
stdenv.mkDerivation {
  pname = "downhill-revived";
  inherit version src;

  nativeBuildInputs =
    commonNativeBuildInputs ++ lib.optionals stdenv.hostPlatform.isLinux [ wrapGAppsHook3 ];
  buildInputs = [
    simde
  ]
  ++ lib.optionals stdenv.hostPlatform.isLinux [
    gtk3
    webkitgtk_4_1
  ];

  npmRoot = "port/launcher";
  npmDeps = launcherNpmDeps;

  dontConfigure = true;

  preBuild = ''
    game_executable=${
      lib.escapeShellArg (if gameExecutable == null then "" else toString gameExecutable)
    }
    game_iso=${lib.escapeShellArg (if gameISO == null then "" else toString gameISO)}
    if [ -n "$game_executable" ] && [ -n "$game_iso" ]; then
      echo "Set only one of gameExecutable or gameISO." >&2
      exit 1
    fi
    if [ -z "$game_executable" ] && [ -z "$game_iso" ]; then
      echo "Downhill Revived needs the extracted USA game executable or its disc ISO." >&2
      echo "Use --arg gameExecutable /path/to/SCUS_971.77 or --arg gameISO /path/to/game.iso." >&2
      exit 1
    fi
    mkdir -p iso
    game_hash=4e25a222ad8a475b5d26c2e928e90b5f2b7075eb
    if [ -n "$game_executable" ]; then
      test -f "$game_executable" || { echo "Game executable does not exist: $game_executable" >&2; exit 1; }
      test "$(sha1sum "$game_executable" | cut -d " " -f 1)" = "$game_hash" || { echo "SCUS_971.77 is not the expected USA executable" >&2; exit 1; }
      cp "$game_executable" iso/SCUS_971.77
    else
      test -f "$game_iso" || { echo "Game ISO does not exist: $game_iso" >&2; exit 1; }
      disc_file=$(bsdtar -tf "$game_iso" 2>/dev/null | awk '{ n = split($0, parts, "/"); if (tolower(parts[n]) == "scus_971.77") { print; exit } }') || true
      if [ -z "$disc_file" ]; then
        echo "Game ISO does not contain SCUS_971.77." >&2
        exit 1
      fi
      bsdtar -xOf "$game_iso" "$disc_file" > iso/SCUS_971.77
      test "$(sha1sum iso/SCUS_971.77 | cut -d " " -f 1)" = "$game_hash" || { echo "SCUS_971.77 in the ISO is not the expected USA executable" >&2; exit 1; }
    fi
    export DHD_DEVCACHES="$TMPDIR/devcaches"
    mkdir -p "$DHD_DEVCACHES/downloads"
    cp ${sdlSource} "$DHD_DEVCACHES/downloads/SDL3-3.4.18.tar.gz"
    export WASI_SYSROOT="${wasiSysroot}"
    export WABT_DIR="${wabt}"
    export SIMDE_DIR="${simde}/include"
    export CC="${llvmPackages_23.clang}/bin/clang"
    export CARGO_HOME="$TMPDIR/cargo"
    export RUSTUP_HOME="$TMPDIR/rustup"
    git init -q
    git config user.name "Nix builder"
    git config user.email "nix-builder@localhost"
    git add -A
    git -c commit.gpgsign=false commit -qm "Pinned upstream source"
    ${cargoConfig renderCargoDeps}
    python tools/split.py
  '';

  buildPhase = ''
    runHook preBuild
    python port/tools/build_wasm.py
    python port/tools/build_host64.py --target ${target} --release build/wasm/dhd_core.wasm --wabt "${wabt}" --simde "${simde}/include"
    ${cargoConfig launcherCargoDeps}
    python port/tools/build_launcher.py --platform ${launcherPlatform}
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/libexec/downhill-revived" "$out/bin"
    game="build/host64-${if stdenv.hostPlatform.isDarwin then "macos" else "linux"}/dhd64"
    launcher="port/launcher/src-tauri/target/release/DownhillRevived"
    install -m755 "$game" "$out/libexec/downhill-revived/dhd64"
    install -m755 "$launcher" "$out/libexec/downhill-revived/DownhillRevived"
    install -m644 recomplauncher.json "$out/libexec/downhill-revived/recomplauncher.json"
    install -m644 port/release/README.txt "$out/libexec/downhill-revived/README.txt"
    install -m644 LICENSE "$out/libexec/downhill-revived/LICENSE.txt"
    makeWrapper "$out/libexec/downhill-revived/DownhillRevived" "$out/bin/downhill-revived" \
      --prefix PATH : ${lib.makeBinPath [ stdenv.cc.cc ]}
    runHook postInstall
  '';

  meta = {
    description = "Source-built PC port of Downhill Domination";
    homepage = "https://github.com/skuza-oss/downhill-revived";
    license = lib.licenses.gpl3Plus;
    mainProgram = "downhill-revived";
    platforms = [
      "x86_64-linux"
      "aarch64-darwin"
    ];
  };
}
