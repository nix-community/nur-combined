{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchzip,
  cmake,
  ninja,
  pkg-config,
  sdl3,
  zlib,
  makeWrapper,
  python3,
  curl,
  git,
  gnutar,
  gzip,
  zstd,
  unzip,
  which,
  nix,
  nixfmt,
  hactool,
  writeShellApplication,
  fetchurl,
  runCommand,
  p7zip,
  gameFolder ? null,
  baseNsp ?
    let
      file7z = fetchurl {
        url = "https://share.248916b01b1deb581bfed0113d9b482d.r2.cloudflarestorage.com/public/o_d6693c982cb947d363?X-Amz-Algorithm=AWS4-HMAC-SHA256&X-Amz-Content-Sha256=UNSIGNED-PAYLOAD&X-Amz-Credential=f047ff13c41da71530260bde98443914%2F20261202%2Fauto%2Fs3%2Faws4_request&X-Amz-Date=20261202T112820Z&X-Amz-Expires=3600&X-Amz-Signature=5c980af9a7fc4e321da0531e5da8bb2abce01ebd170dc460e584f2678f0c01c8&X-Amz-SignedHeaders=host&response-content-disposition=attachment%3B%20filename%3D%22Animal%20Crossing%20New%20Horizons%20%28NSP%29%28Base%20Game%29.7z%22%3B%20filename%2A%3DUTF-8%27%27Animal%2520Crossing%2520New%2520Horizons%2520%28NSP%29%28Base%2520Game%29.7z&response-content-type=application%2Fx-7z-compressed&x-amz-checksum-mode=ENABLED&x-id=GetObject";
        hash = "sha256-+u/1R+yWzuyxA2ws6WLSzb24qTB7EZktIVEd/j3uKcQ=";
      };
    in
    runCommand "base-nsp" { } ''

    '',
  updateNsp ? null,
  keys ? fetchFromGitHub {
    owner = "AfterHrs";
    repo = "prodkeys";
    rev = "2992bc31895df705cccd57d820d76527b33a4b8a";
    hash = "sha256-z84ckiBKTNSofs9FbUfRVKNWeEnvFg/yhboeTpVgs+4=";
  },
}:

assert updateNsp == null || baseNsp != null;
assert baseNsp == null || gameFolder == null;

let
  # CMake FetchContent dependencies are staged here so configuration stays offline.
  imgui = fetchFromGitHub {
    owner = "ocornut";
    repo = "imgui";
    tag = "v1.91.9";
    hash = "sha256-a9qmk7sN/ZZul5VvDoa11frblYDaZLcvfs/WQLZ2KJY=";
  };

  mbedtls = fetchzip {
    url = "https://github.com/Mbed-TLS/mbedtls/releases/download/mbedtls-3.6.7/mbedtls-3.6.7.tar.bz2";
    hash = "sha256-t1ZPeFA3ftKaEIaXQ7RXZEsiOAYK4KSSm55SFr9g17A=";
  };

  zstd = fetchzip {
    url = "https://github.com/facebook/zstd/releases/download/v1.5.7/zstd-1.5.7.tar.gz";
    hash = "sha256-tNFWIT9ydfozB8dWcmTMuZLCQmQudTFJIkSr0aG7S44=";
  };

  # macOS configures the native Metal backend, whose SPIRV-Cross is fetched at
  # configure time. Pin it and point FetchContent at the local checkout.
  spirv-cross = fetchFromGitHub {
    owner = "KhronosGroup";
    repo = "SPIRV-Cross";
    tag = "vulkan-sdk-1.4.309.0";
    hash = "sha256-ctSMpvw9Wx/IiF0jOGkLmNUAQk855Hf9RwTWYz7mk+k=";
  };
in
stdenv.mkDerivation (finalAttrs: {
  pname = "projectdodo";
  version = "0.12.1-unstable-2026-12-01";

  src = fetchFromGitHub {
    owner = "Nycolazs";
    repo = "ProjectDodo";
    rev = "d614b8d9f9c6a7d6b1ad5a6b074f4a84f285d679";
    hash = "sha256-knPrJjdQmYws6ATbd59aSB2duirfY+9ckcOu+gXx/oI=";
  };

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
    makeWrapper
    python3
    curl
    git
    gnutar
    gzip
    zstd
    unzip
    which
  ];

  buildInputs = [
    sdl3
    zlib
  ];

  # The setup script below the launcher writes its venv and third-party tools
  # into <repo>/private, so point the launcher at a writable copy of the
  # checkout instead of the read-only store path baked in by CMake.
  postPatch = ''
    substituteInPlace launcher/files.cpp \
      --replace-fail \
        'starts.push_back(NX_LAUNCHER_SOURCE_DIR);' \
        'if (const char* override = std::getenv("ACNH_RECOMP_SOURCE_DIR")) starts.push_back(override); starts.push_back(NX_LAUNCHER_SOURCE_DIR);'
    substituteInPlace launcher/pages.cpp \
      --replace-fail \
        'bool g_express = false;' \
        'bool g_express = false; bool g_game_argument = false;'
    substituteInPlace launcher/pages.cpp \
      --replace-fail \
        'if (std::string g = s.get("files.game"); is_dir(g)) set_item(g_game, Kind::Game, g);' \
        'if (const char* game = std::getenv("PROJECTDODO_GAME_FOLDER"); game && is_dir(game)) set_item(g_game, Kind::Game, game), g_game_argument = true; else if (std::string g = s.get("files.game"); is_dir(g)) set_item(g_game, Kind::Game, g);'
    substituteInPlace launcher/pages.cpp \
      --replace-fail \
        'if (g_express) pick(kPickGame);' \
        'if (g_express) { if (g_game_argument) express_continue(); else pick(kPickGame); }'
  '';

  env.NX_RELEASE_VERSION = "v${finalAttrs.version}";

  cmakeFlags = [
    "-DNX_GAME=acnh"
    "-DNX_IMGUI_DIR=${imgui}"
    "-DFETCHCONTENT_SOURCE_DIR_MBEDTLS=${mbedtls}"
    "-DFETCHCONTENT_SOURCE_DIR_ZSTD=${zstd}/build/cmake"
    "-DFETCHCONTENT_SOURCE_DIR_SPIRV_CROSS=${spirv-cross}"
    "-DFETCHCONTENT_FULLY_DISCONNECTED=ON"
    "-DCMAKE_BUILD_TYPE=Release"
  ];

  # Only the launcher is built: the game's executable needs the user's own
  # recompiled game code, so it cannot be built in a Nix build.
  buildPhase = ''
    runHook preBuild
    cmake --build . --target acnhrecomp_launcher
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    # The launcher runs tools/setup_acnh.py from its checkout, so ship the
    # repository tree with it (no game files exist in it).
    mkdir -p "$out/share/acnhrecomp" "$out/libexec"
    cp -R ${finalAttrs.src}/. "$out/share/acnhrecomp/"

    install -Dm755 acnhrecomp_launcher "$out/libexec/acnhrecomp_launcher"
    makeWrapper "$out/libexec/acnhrecomp_launcher" "$out/bin/acnhrecomp" \
      --run '
        state="''${ACNH_RECOMP_STATE:-''${XDG_DATA_HOME:-$HOME/.local/share}/acnhrecomp/src}"
        mkdir -p "$state"
        cp -Rf "${placeholder "out"}/share/acnhrecomp/." "$state"/
        chmod -R u+w "$state"
        export ACNH_RECOMP_SOURCE_DIR="$state"
        if [[ -n "''${PROJECTDODO_BASE_NSP:-}" ]]; then
          : "''${PROJECTDODO_KEYS:?Set PROJECTDODO_KEYS to prod.keys or its containing directory}"
          game="$state/nsp-extracted"
          args=(--base "$PROJECTDODO_BASE_NSP" --keys "$PROJECTDODO_KEYS" --out "$game")
          if [[ -n "''${PROJECTDODO_UPDATE_NSP:-}" ]]; then
            args+=(--update "$PROJECTDODO_UPDATE_NSP")
          fi
          python3 ${./extract_nsp.py} "''${args[@]}"
          export NX_LAUNCHER_PAGE=prepare
          export NX_LAUNCHER_PREPARE_IN="$game"
        elif [[ -n "''${PROJECTDODO_UPDATE_NSP:-}" ]]; then
          echo "PROJECTDODO_UPDATE_NSP requires PROJECTDODO_BASE_NSP" >&2
          exit 2
        fi
      ' \
      ${
        lib.optionalString (baseNsp != null) ''
          --set-default PROJECTDODO_BASE_NSP ${lib.escapeShellArg ((toString baseNsp))} \
        ''
      } \
      ${
        lib.optionalString (updateNsp != null) ''
          --set-default PROJECTDODO_UPDATE_NSP ${lib.escapeShellArg ((toString updateNsp))} \
        ''
      } \
      ${
        lib.optionalString (keys != null) ''
          --set-default PROJECTDODO_KEYS ${lib.escapeShellArg ((toString keys))} \
        ''
      } \
      ${
        lib.optionalString (gameFolder != null) ''
          --set PROJECTDODO_GAME_FOLDER ${lib.escapeShellArg (toString gameFolder)} \
        ''
      } \
      --prefix PATH : ${
        lib.makeBinPath [
          python3
          curl
          git
          gnutar
          gzip
          zstd
          unzip
          which
          cmake
          ninja
          pkg-config
          hactool
        ]
      }

    runHook postInstall
  '';

  # A supplied dump selects Project Dodo's first-run express setup path; leaving
  # this unset keeps the upstream file-selection flow.
  passthru.updateScript = writeShellApplication {
    name = "update-projectdodo";
    runtimeInputs = [
      git
      nix
      nixfmt
      python3
    ];
    text = ''
      python3 ${./update.py}
    '';
  };

  meta = {
    description = "Native Animal Crossing: New Horizons recompilation launcher";
    longDescription = ''
      Project Dodo is a native recompilation of Animal Crossing: New Horizons.
      This package builds its launcher from source. The launcher can prepare a
      playable build from the user's own extracted game files; game-derived
      code is generated locally by the launcher and is not included here.
    '';
    homepage = "https://github.com/Nycolazs/ProjectDodo";
    changelog = "https://github.com/Nycolazs/ProjectDodo/commits/main";
    license = lib.licenses.gpl3Plus;
    mainProgram = "acnhrecomp";
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    # Building the launcher is self-contained, but running its setup needs the
    # user's game dump and network access.
    hydraPlatforms = [ ];
  };
})
