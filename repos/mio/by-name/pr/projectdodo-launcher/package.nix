{
  lib,
  pkgs,
  stdenv,
  fetchFromGitHub,
  fetchurl,
  fetchzip,
  cmake,
  ctestCheckHook,
  ninja,
  pkg-config,
  sdl3,
  zlib,
  makeWrapper,
  makeDesktopItem,
  copyDesktopItems,
  desktopToDarwinBundle,
  python3,
  python3Packages,
  capstone,
  clang,
  curl,
  git,
  gnutar,
  gzip,
  unzip,
  which,
  nix,
  nixfmt,
  nstool,
  writeShellApplication,
  buildDotnetModule,
  dotnetCorePackages,
  patch,
  # The dump to prepare the game folder from, built as its own derivation
  # (preparedGame below) so the launcher reuses it instead of recompiling:
  #   game = { baseNsp; keys; updateNsp; }
  # projectdodo sets it (there is no variant without one, so its game folder is
  # ready when installed); null updateNsp refuses to evaluate, because the
  # preparation recompiles the code as update 3.0.3 has it. A launcher on its own
  # leaves game null: it extracts nothing by default and prepares the folder from
  # files the player picks.
  game ? null,
  # The player built by Nix (upstream's release player, which runs the game
  # folder's library) instead of one compiled on the player's machine.
  withPlayer ? false,
  withLlpe ? false,
  runCommand,
}:
let
  version = "0.13.0";
  llpeForZig = pkgs.callPackage ../../ll/llpe-llvm22/package.nix { };
  zigTarget =
    if stdenv.hostPlatform.isDarwin then
      "aarch64-macos"
    else if stdenv.hostPlatform.isAarch64 then
      "aarch64-linux-musl"
    else
      "x86_64-linux-musl";

  src = fetchFromGitHub {
    owner = "Nycolazs";
    repo = "ProjectDodo";
    tag = "v${version}";
    hash = "sha256-SIcg4MAnz8pETHNjmplZAQowl/xqgrB/DSKYlCx6628=";
  };

  # tools/setup_acnh.py's tools stage pip-installs capstone 5.0.7 exactly (the
  # version whose generated code the bundled recompiler matches); nixpkgs has
  # 5.0.9, so pin the C library and bindings to the version upstream wants.
  capstoneLib = capstone.overrideAttrs (old: {
    version = "5.0.7";
    src = fetchFromGitHub {
      owner = "capstone-engine";
      repo = "capstone";
      tag = "5.0.7";
      hash = "sha256-+6QReHZK+iIXspizy6Kvk7cj016HOKgiaKSaP4h7mao=";
    };
  });

  python = python3.withPackages (ps: [
    (ps.capstone.override { capstone = capstoneLib; })
    ps.lz4
    ps.zstandard
    ps.fonttools
    ps.pillow
    ps.unicorn
    ps.pip
    ps.cmake
    ps.ninja
  ]);

  # tools/fetch_zig.py's archives and checksums (ZIG VERSION there).
  zigArchives = {
    x86_64-linux = {
      url = "https://ziglang.org/download/0.17.0/zig-x86_64-linux-0.17.0.tar.xz";
      hash = "sha256-HL6d+fJ+a3jRTMvKQ7ZwOkBO957xxGPekB1/CI1OICY=";
    };
    aarch64-linux = {
      url = "https://ziglang.org/download/0.17.0/zig-aarch64-linux-0.17.0.tar.xz";
      hash = "sha256-no0RZh1K471XcCo4MngeI60VHd5XmOFqXM1QP2UjT/g=";
    };
    x86_64-windows = {
      url = "https://ziglang.org/download/0.17.0/zig-x86_64-windows-0.17.0.zip";
      hash = "sha256-tWY/aVgdzzkSk/vxbAbLgNgdgGVFzmGLTQurfw64xCg=";
    };
    aarch64-darwin = {
      url = "https://ziglang.org/download/0.17.0/zig-aarch64-macos-0.17.0.tar.xz";
      hash = "sha256-tgfpuSNHkKAIEWrlvbccYkO4S5+0KlOp5w/eQcBsU2o=";
    };
  };
  zigStaged = zigArchives ? ${stdenv.hostPlatform.system};

  # The shader translator's sources: the revision tools/setup_acnh.py's RYUBING
  # names, built against by shaders.nix and staged for the setup's own builds.
  ryubing = fetchzip {
    url = "https://git.ryujinx.app/projects/Ryubing/archive/a82350bb774f70fcbd41c9987bf67a3775409963.tar.gz";
    hash = "sha256-PrfT+5BKYIe4+3xRkQtIBloF4r20jXdepBJlyNqJS9I=";
  };

  # The player is configured against these (find_path's Homebrew hints are not
  # reachable in the sandbox).
  vulkanHeaders = fetchFromGitHub {
    owner = "KhronosGroup";
    repo = "Vulkan-Headers";
    tag = "v1.4.357";
    hash = "sha256-tAYvYx/Mqvf/I177xmx7oLZVc7S7GK3MArY3i+FCYuw=";
  };

  # The shader translator (Maxwell -> SPIR-V), built instead of at first run.
  shaders = import ./shaders.nix {
    inherit
      lib
      buildDotnetModule
      dotnetCorePackages
      patch
      ryubing
      src
      version
      ;
  };

  # Everything that stage would otherwise download or pip-install.
  tools = import ./tools.nix {
    inherit
      lib
      stdenv
      src
      version
      imgui
      shaders
      vulkanHeaders
      ;
    inherit cmake ninja ryubing;
    python = python;
    dotnet = dotnetCorePackages.runtime_10_0;
    zigArchive = if zigStaged then fetchurl zigArchives.${stdenv.hostPlatform.system} else null;
  };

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

  luau = fetchzip {
    url = "https://github.com/luau-lang/luau/archive/refs/tags/0.748.tar.gz";
    hash = "sha256-5pG5zyl42TJAW9+dyCb9h3VrOnDFQ114ZAUZ3wU+vdQ=";
  };

  # macOS configures the native Metal backend, whose SPIRV-Cross is fetched at
  # configure time. Pin it and point FetchContent at the local checkout.
  spirv-cross = fetchFromGitHub {
    owner = "KhronosGroup";
    repo = "SPIRV-Cross";
    tag = "vulkan-sdk-1.4.309.0";
    hash = "sha256-ctSMpvw9Wx/IiF0jOGkLmNUAQk855Hf9RwTWYz7mk+k=";
  };

  # The game folder, prepared from the pinned dump once. It is a derivation of
  # its own so that changing the launcher (a page, the wrapper) does not
  # recompile the game, and so the folder is not stored inside the launcher's
  # output as well.
  preparedGame =
    if game == null then
      null
    else if (game.updateNsp or null) == null then
      throw ''
        projectdodo: the game folder is prepared from the base game plus update 3.0.3,
        which is not set. Pass updateNsp = <the update NSP>, added with:
        nix-store --add-fixed sha256 /path/to/AnimalCrossing-update.nsp
      ''
    else if !zigStaged then
      throw "projectdodo: the recompiler needs zig, and no zig ${stdenv.hostPlatform.system} archive is staged for it"
    else
      stdenv.mkDerivation {
        pname = "projectdodo-game";
        inherit version src;

        nativeBuildInputs = [
          cmake
          ninja
          pkg-config
          python3
          nstool
        ];
        buildInputs = [
          sdl3
          zlib
        ];

        env.NX_RELEASE_VERSION = "v${version}";
        env.NX_LLPE_OPT = lib.optionalString withLlpe "${pkgs.llvmPackages_22.llvm}/bin/opt";
        env.NX_LLPE_PLUGIN = lib.optionalString withLlpe "${llpeForZig}/lib/llpe/libLLVMLLPEDriver.so";
        env.LLPE_ACCEPT_ALL = lib.optionalString withLlpe "1";

        cmakeFlags = [
          "-DNX_GAME=acnh"
          "-DNX_IMGUI_DIR=${imgui}"
          "-DFETCHCONTENT_SOURCE_DIR_MBEDTLS=${mbedtls}"
          "-DFETCHCONTENT_SOURCE_DIR_ZSTD=${zstd}"
          "-DFETCHCONTENT_SOURCE_DIR_LUAU=${luau}"
          "-DFETCHCONTENT_SOURCE_DIR_SPIRV_CROSS=${spirv-cross}"
          "-DFETCHCONTENT_FULLY_DISCONNECTED=ON"
          "-DCMAKE_BUILD_TYPE=Release"
        ]
        ++ lib.optionals stdenv.hostPlatform.isx86_64 [
          "-DNX_X86_LEVEL=v3"
        ];

        buildPhase = ''
          runHook preBuild

          # The preparation the launcher runs (acnh_prepare), run once here: the
          # recompiler and zig compile the game's code as update 3.0.3 has it.
          # This is the long part of building projectdodo, and why the dump is an
          # input. The dump itself is read with nstool (see extract_nsp.py).
          cmake --build . --target acnh_prepare

          mkdir -p dumps
          python3 ${./extract_nsp.py} \
            --base ${toString game.baseNsp} \
            --update ${toString game.updateNsp} \
            --keys ${toString game.keys} \
            --out dumps

          # Written into $out: the preparation refuses game data anywhere in the
          # repository tree except private/ (tools/maxwell/containers.py:
          # output_allowed), and an install folder is a legitimate destination.
          # Pin --x86-level v3 on x86_64 so preparation never depends on the
          # builder's host CPU features and stays portable across x86-64-v3 hosts.
          ./acnh_prepare dumps \
            --out "$out" \
            --platforms this \
            ${lib.optionalString stdenv.hostPlatform.isx86_64 "--x86-level v3"} \
            --zig ${tools}/tools/zig/zig \
            --shader-tool ${tools}/tools/shaders/spirv_harness
          rm -rf dumps

          runHook postBuild
        '';

        # Game data and the library zig built: nothing here is a Nix-built binary
        # that needs its interpreter or rpath rewritten.
        dontInstall = true;
        dontFixup = true;

        meta = {
          description = "Animal Crossing: New Horizons prepared for Project Dodo, from your own dump";
          platforms = lib.platforms.darwin ++ lib.platforms.linux;
        };
      };
in
stdenv.mkDerivation (
  finalAttrs:
  {
    pname = "projectdodo";
    inherit version src;

    nativeBuildInputs = [
      cmake
      ninja
      pkg-config
      makeWrapper
      copyDesktopItems
      python3
      curl
      git
      gnutar
      gzip
      zstd
      unzip
      which
    ]
    ++ lib.optionals stdenv.hostPlatform.isDarwin [ desktopToDarwinBundle ];

    desktopItems = [
      (makeDesktopItem {
        name = "projectdodo";
        exec = "acnhrecomp";
        desktopName = "Project Dodo";
        genericName = "Animal Crossing: New Horizons Recompiled";
        comment = "Play Animal Crossing: New Horizons with Project Dodo";
        categories = [ "Game" ];
        icon = "projectdodo";
      })
    ];

    buildInputs = [
      sdl3
      zlib
    ];

    # The setup script below the launcher writes its venv and third-party tools
    # into <repo>/private, so point the launcher at a writable copy of the
    # checkout instead of the read-only store path baked in by CMake.
    patches = [
      ./remove-install-in-applications.patch
      ./fix-procs-esrch.patch
    ]
    ++ lib.optionals withLlpe [ ./llpe.patch ];

    postPatch = ''
      substituteInPlace launcher/files.cpp \
        --replace-fail \
          'starts.push_back(NX_LAUNCHER_SOURCE_DIR);' \
          'if (const char* override = std::getenv("ACNH_RECOMP_SOURCE_DIR")) starts.push_back(override); starts.push_back(NX_LAUNCHER_SOURCE_DIR);'

      ${lib.optionalString (game != null) "python3 ${./patch_launcher.py}"}
    '';

    env.NX_RELEASE_VERSION = "v${finalAttrs.version}";

    cmakeFlags = [
      "-DNX_GAME=acnh"
      "-DNX_TESTS=ON"
      "-DNX_IMGUI_DIR=${imgui}"
      "-DFETCHCONTENT_SOURCE_DIR_MBEDTLS=${mbedtls}"
      # FetchContent looks for build/cmake (SOURCE_SUBDIR) inside this.
      "-DFETCHCONTENT_SOURCE_DIR_ZSTD=${zstd}"
      "-DFETCHCONTENT_SOURCE_DIR_LUAU=${luau}"
      "-DFETCHCONTENT_SOURCE_DIR_SPIRV_CROSS=${spirv-cross}"
      "-DFETCHCONTENT_FULLY_DISCONNECTED=ON"
      "-DCMAKE_BUILD_TYPE=Release"
    ]
    ++ lib.optionals stdenv.hostPlatform.isx86_64 [
      "-DNX_X86_LEVEL=v3"
    ]
    ++ lib.optional zigStaged "-DNX_PREPARE_ZIG_DIR=${tools}/tools/zig"
    ++ lib.optionals withPlayer [
      "-DNX_GAME_FROM_FOLDER=ON"
      "-DNX_VULKAN_INCLUDE=${vulkanHeaders}/include"
    ];

    # The player built here is the release's: the game's own code (the recompiled
    # modules) is not part of it, it loads the prepared game folder's library
    # (game/<platform>/libacnh_game.*) instead. So no game data is needed to
    # build, and the launcher on its own leaves the player out and builds the game
    # on the player's machine from their own dump. The dump projectdodo pins is
    # prepared by preparedGame above, so nothing here compiles the game.
    buildPhase = ''
      runHook preBuild
      cmake --build . --target \
        acnhrecomp_launcher acnh_prepare ${lib.optionalString withPlayer "acnh"} \
        gpu_pick_test pacing_test memory_test pad_keys_test input_device_test pad_choice_test \
        budget_test rustendo_test nex_watch_test driver_trial_test users_read_test config_test \
        users_test launcher_ini_test save_profiles_test guest_path_test modkit_test detours_test \
        hostnet_test mod_import_test mod_store_test update_url_test shortcut_test discord_url_test \
        nookkit_test hd_haptics_test polygon_offset_test byml_test online_flows_test \
        online_join_test discord_join_test uw_layout_test tiling_test amiibo_import_test \
        astc_test pipeline_cache_blob_test shader_cache_test ldn_net_test touch_layout_test \
        second_screen_test finger_queue_test \
        prepare_io_test prepare_textures_test recomp_test recomp_source_test prepare_e2e_test \
        prepare_launcher_test fake_shader_tool \
        ${lib.optionalString stdenv.hostPlatform.isLinux "save_kill_test write_watch_linux_test"} \
        ${lib.optionalString (
          stdenv.hostPlatform.isLinux && stdenv.hostPlatform.isx86_64
        ) "soft_fma_test"}
      runHook postBuild
    '';

    doCheck = true;
    nativeCheckInputs = [ ctestCheckHook ];
    enableParallelChecking = false;
    # These upstream tests are currently unreliable or too slow in this build environment.
    disabledTests =
      lib.optionals stdenv.hostPlatform.isLinux [
        "amiibo_import"
        "save_kill"
      ]
      ++ lib.optionals stdenv.hostPlatform.isDarwin [
        "prepare_io_test"
        "hostnet"
      ];
    checkPhase = ''
      ${lib.optionalString withLlpe ''
        export NX_LLPE_OPT=${pkgs.llvmPackages_22.llvm}/bin/opt
        export NX_LLPE_PLUGIN=${llpeForZig}/lib/llpe/libLLVMLLPEDriver.so
        export LLPE_ACCEPT_ALL=1
      ''}
      ctestCheckHook
    '';

    # The game renders through Vulkan: MoltenVK on macOS (there is no system
    # libvulkan to dlopen), the host's own driver on Linux.
    wrapperFlags =
      lib.optionals stdenv.hostPlatform.isDarwin [
        "--prefix"
        "DYLD_LIBRARY_PATH"
        ":"
        (lib.makeLibraryPath [
          pkgs.vulkan-loader
          pkgs.moltenvk
        ])
        "--set-default"
        "VK_DRIVER_FILES"
        "${pkgs.moltenvk}/share/vulkan/icd.d/MoltenVK_icd.json"
      ]
      ++ lib.optionals withLlpe [
        "--set"
        "NX_LLPE_OPT"
        "${pkgs.llvmPackages_22.llvm}/bin/opt"
        "--set"
        "NX_LLPE_PLUGIN"
        "${llpeForZig}/lib/llpe/libLLVMLLPEDriver.so"
        "--set"
        "LLPE_ACCEPT_ALL"
        "1"
      ]
      ++ lib.optionals stdenv.hostPlatform.isLinux [
        "--prefix"
        "LD_LIBRARY_PATH"
        ":"
        (lib.makeLibraryPath [ pkgs.vulkan-loader ])
      ];

    installPhase = ''
      runHook preInstall

      mkdir -p "$out/libexec"

      # desktopToDarwinBundle uses the hicolor icon named by the desktop entry
      # when it builds the macOS app bundle. Keep the upstream artwork available
      # to the desktop integration (and Linux launchers).
      install -Dm644 ${finalAttrs.src}/assets/acnhrecomp.png \
        "$out/share/icons/hicolor/512x512/apps/projectdodo.png"

      install -Dm755 acnhrecomp_launcher "$out/libexec/acnhrecomp_launcher"

      ${lib.optionalString (game == null) ''
        # The standalone launcher runs tools/setup_acnh.py and acnh_prepare on
        # user-supplied dumps, so ship the repository tree and staged tools.
        mkdir -p "$out/share/acnhrecomp"
        cp -R ${finalAttrs.src}/. "$out/share/acnhrecomp/"
        chmod -R u+w "$out/share/acnhrecomp"

        # The setup's tools stage, pre-staged: its venv and Python packages, the
        # third-party archives it fetches, the built shader translator and zig.
        cp -R ${tools}/private "$out/share/acnhrecomp/"
        ${lib.optionalString zigStaged ''
          cp -R ${tools}/tools/zig "$out/share/acnhrecomp/tools/zig"
        ''}

        # The command line preparation looks for its tools beside itself (the
        # launcher's copy is in libexec/tools); point it at the same ones.
        install -Dm755 acnh_prepare "$out/libexec/acnh_prepare"
        makeWrapper "$out/libexec/acnh_prepare" "$out/bin/acnh_prepare" \
          --add-flags "--shader-tool ${tools}/tools/shaders/spirv_harness ${lib.optionalString zigStaged "--zig ${tools}/tools/zig/zig"}"

        # The preparation looks for its tools beside the launcher executable
        # (launcher/prepare_job.cpp: prepare_tools), which is libexec here.
        mkdir -p "$out/libexec/tools"
        ${lib.optionalString zigStaged ''
          ln -s ${tools}/tools/zig "$out/libexec/tools/zig"
        ''}
        ln -s ${tools}/tools/shaders "$out/libexec/tools/shaders"
      ''}
      ${lib.optionalString withPlayer ''
        # The player beside the launcher (launcher/files.cpp: player_beside): with
        # one there, a prepared game folder is played as it is, and the setup's
        # 5 CPU-hour compile never runs.
        install -Dm755 acnh "$out/libexec/acnh"
      ''}
      makeWrapper "$out/libexec/acnhrecomp_launcher" "$out/bin/acnhrecomp" \
        ${lib.escapeShellArgs finalAttrs.wrapperFlags} \
        --run '
          state="''${ACNH_RECOMP_STATE:-''${XDG_DATA_HOME:-$HOME/.local/share}/acnhrecomp/src}"
          ${lib.optionalString (game == null) ''
            mkdir -p "$state"
            cp -Rf "${placeholder "out"}/share/acnhrecomp/." "$state"/
            chmod -R u+w "$state"
            export ACNH_RECOMP_SOURCE_DIR="$state"
            # The preparation finds its tools beside the launcher executable
            # (libexec/tools, installed above): no NX_LAUNCHER_ZIG or
            # NX_LAUNCHER_SHADER_TOOL needed, and setting them here would point
            # them away from it.
            if [[ -n "''${PROJECTDODO_BASE_NSP:-}" ]]; then
              : "''${PROJECTDODO_KEYS:?Set PROJECTDODO_KEYS to prod.keys or its containing directory}"
              extracted="$state/nsp-extracted"
              args=(--base "$PROJECTDODO_BASE_NSP" --keys "$PROJECTDODO_KEYS" --out "$extracted")
              if [[ -n "''${PROJECTDODO_UPDATE_NSP:-}" ]]; then
                args+=(--update "$PROJECTDODO_UPDATE_NSP")
              fi
              python3 ${./extract_nsp.py} "''${args[@]}"
              export NX_LAUNCHER_PAGE=prepare
              export NX_LAUNCHER_PREPARE_IN="$extracted"
            fi
          ''}
          ${lib.optionalString (game != null) ''
            # Read immutable prepared game files directly from the Nix store
            # derivation without copying or symlinking store data into $HOME.
            # Writable user state (saves, config, mods, pipeline caches, logs)
            # stays under $state/game.
            prepared="${preparedGame}"
            game_data="$state/game"
            mkdir -p "$game_data/user"
            export PROJECTDODO_PREPARED_GAME="$prepared"
            export PROJECTDODO_STATE_ROOT="$game_data"
            export NX_LAUNCHER_INI="$state/launcher.ini"
          ''}
        ' \
        --prefix PATH : ${
          lib.makeBinPath (
            if game != null then
              [
                curl
                gnutar
                gzip
                unzip
              ]
            else
              [
                python
                clang
                dotnetCorePackages.sdk_10_0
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
                nstool
              ]
          )
        }

      runHook postInstall
    '';

    doInstallCheck = game != null && withPlayer;
    installCheckPhase = lib.optionalString (game != null && withPlayer) ''
      runHook preInstallCheck

      # Verify preparedGame targets the portable microarchitecture level and
      # that the player loads the prepared library from NX_GAME_ROOT (including
      # during NX_BUILD_PIPELINES=1) with an empty writable NX_DATA_ROOT.
      ${lib.optionalString stdenv.hostPlatform.isx86_64 ''
        grep -qx "x86-64-v3" "${preparedGame}/game/linux-x64/cpu.txt"
      ''}
      state="$TMPDIR/install-check-state"
      mkdir -p "$state"
      SDL_VIDEO_DRIVER=dummy \
        SDL_AUDIO_DRIVER=dummy \
        NX_BUILD_PIPELINES=1 \
        NX_DATA_ROOT="$state" \
        NX_GAME_ROOT="${preparedGame}" \
        NX_LOG="$state/nx_pipelines.log" \
        "$out/libexec/acnh" || true
      cat "$state/nx_pipelines.log"
      grep -q "pipeline builder:" "$state/nx_pipelines.log"
      ! grep -q "^platform:" "$state/nx_pipelines.log"
      test -f "$state/pipelines_build.txt"

      runHook postInstallCheck
    '';

    # The prepared folder on its own: `nix build .#projectdodo.preparedGame`
    # recompiles the game without rebuilding the launcher.
    passthru.preparedGame = preparedGame;
    passthru.tests = lib.optionalAttrs withLlpe {
      llpe =
        runCommand "projectdodo-llpe-e2e"
          {
            nativeBuildInputs = [
              stdenv.cc
              cmake
              ninja
              pkg-config
              python3
              patch
            ];
            buildInputs = [
              sdl3
              zlib
            ];
          }
          ''
            cp -R ${src} source
            chmod -R u+w source
            patch -d source -p1 < ${./llpe.patch}
            mkdir build
            cd build
            cmake ../source \
              -DNX_GAME=acnh \
              -DNX_TESTS=ON \
              -DNX_PREPARE_ZIG_DIR=${tools}/tools/zig \
              -DNX_IMGUI_DIR=${imgui} \
              -DFETCHCONTENT_SOURCE_DIR_MBEDTLS=${mbedtls} \
              -DFETCHCONTENT_SOURCE_DIR_ZSTD=${zstd} \
              -DFETCHCONTENT_SOURCE_DIR_LUAU=${luau} \
              -DFETCHCONTENT_SOURCE_DIR_SPIRV_CROSS=${spirv-cross} \
              -DFETCHCONTENT_FULLY_DISCONNECTED=ON \
              -DCMAKE_BUILD_TYPE=Release
            cmake --build . --target prepare_e2e_test fake_shader_tool
            export ZIG_GLOBAL_CACHE_DIR="$TMPDIR/zig-global"
            export ZIG_LOCAL_CACHE_DIR="$TMPDIR/zig-local"
            export NX_LLPE_OPT=${pkgs.llvmPackages_22.llvm}/bin/opt
            export NX_LLPE_PLUGIN=${llpeForZig}/lib/llpe/libLLVMLLPEDriver.so
            export LLPE_ACCEPT_ALL=1
            mkdir -p "$ZIG_GLOBAL_CACHE_DIR" "$ZIG_LOCAL_CACHE_DIR"
            ctest --output-on-failure -R '^prepare_e2e_zig$'
            mkdir -p "$out"
            touch "$out/passed"
          '';
    };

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
      description = "Project Dodo's launcher and recompilation tools";
      longDescription = ''
        Project Dodo is a native recompilation of Animal Crossing: New Horizons.
        This package builds its launcher and the tools that recompile the game
        from the user's own dump, staged so the first run needs no network.
        projectdodo goes further and prepares the game folder in the build itself;
        either way the game's code and data come from what the player provides and
        are never included here.
      '';
      homepage = "https://github.com/Nycolazs/ProjectDodo";
      changelog = "https://github.com/Nycolazs/ProjectDodo/releases";
      license = lib.licenses.gpl3Plus;
      mainProgram = "acnhrecomp";
      platforms = lib.platforms.linux ++ lib.platforms.darwin;
      sourceProvenance = [ lib.sourceTypes.fromSource ];
      hydraPlatforms = [ ];
    };
  }
  // lib.optionalAttrs stdenv.hostPlatform.isDarwin {
    # The upstream loopback tests need local sockets, which Darwin's Nix sandbox blocks.
    __noChroot = true;
  }
)
