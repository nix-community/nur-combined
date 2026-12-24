{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchurl,
  applyPatches,
  llvmPackages,
  ninja,
  git,
  makeWrapper,
  makeDesktopItem,
  copyDesktopItems,
  python314,
  vulkan-headers,
  vulkan-loader,
  vulkan-memory-allocator,
  sdl3,
  libopus,
  libvpx,
  zstd,
  xxhash,
  zig,
  shaderc,
  glslang,
  spirv-tools,
  spirv-cross,
  binutils,
  coreutils,
  util-linux,
  patchelf,
  nix,
  nix-update,
  writeShellApplication,
  mkw,
  launcherOnly ? false,
  gameDump ? mkw,
  inputs ? { },
}:

let
  version = "0.1.27";
  isDarwin = stdenv.hostPlatform.isDarwin;
  python = python314.withPackages (ps: [
    ps.fonttools
    ps.lz4
    ps.numpy
  ]);

  # Refresh these archives from upstream's sm86/spec/spec.py through the updater.
  cudaPins = builtins.fromJSON (builtins.readFile ./cuda-pins.json);
  fetchCudaTools =
    host:
    lib.mapAttrsToList (
      _:
      { path, hash }:
      fetchurl {
        url = "https://developer.download.nvidia.com/compute/cuda/redist/${path}";
        inherit hash;
      }
    ) cudaPins.${host};
  cudaTools = lib.optionals (!isDarwin) (
    fetchCudaTools (if stdenv.hostPlatform.isAarch64 then "linux-aarch64" else "linux")
  );
  linuxCudaTools = fetchCudaTools "linux";
  source = fetchFromGitHub {
    owner = "adriadam10";
    repo = "mkw-recomp";
    tag = "v${version}";
    hash = "sha256-vQJ+tFAPVMRQCYIbuPngi5UINTmEF0V2AslIpJtghFo=";
  };
  macosSource = applyPatches {
    name = "mkw-recomp-macos-source";
    src = source;
    patches = [ ./macos.patch ];
  };
  linuxPkgs = if isDarwin then inputs.nixpkgs.legacyPackages.x86_64-linux else null;
  sm86Spec =
    if isDarwin then
      linuxPkgs.runCommand "mkw-recomp-sm86-spec-${version}"
        {
          nativeBuildInputs = [
            linuxPkgs.python314
            linuxPkgs.llvmPackages.clang
            linuxPkgs.patchelf
          ];
        }
        ''
          mkdir -p "$TMPDIR/nvidia"
          ${lib.concatMapStringsSep "\n" (archive: ''
            cp "${archive}" "$TMPDIR/nvidia/${archive.name}"
          '') linuxCudaTools}
          export MKW_NIX_DYLINKER="${linuxPkgs.stdenv.cc.bintools.dynamicLinker}"
          export MKW_NIX_PATCHELF="${linuxPkgs.patchelf}/bin/patchelf"
          export MKW_NIX_RPATH="${
            linuxPkgs.lib.makeLibraryPath [
              linuxPkgs.stdenv.cc.cc
              linuxPkgs.stdenv.cc.libc
            ]
          }"
          ${linuxPkgs.python314}/bin/python ${macosSource}/sm86/spec/spec.py \
            --out "$out" --cache "$TMPDIR/nvidia" --cc ${linuxPkgs.llvmPackages.clang}/bin/clang
          test -s "$out/instructions.json"
        ''
    else
      null;
in
llvmPackages.stdenv.mkDerivation (finalAttrs: {
  pname = if launcherOnly then "mkw-recomp-launcher" else "mkw-recomp";
  inherit version;

  src = source;

  patches = lib.optionals isDarwin [ ./macos.patch ];

  nativeBuildInputs = [
    llvmPackages.bintools
    llvmPackages.llvm
    ninja
    git
    python
    makeWrapper
    copyDesktopItems
  ];

  buildInputs = [
    vulkan-headers
    vulkan-loader
    sdl3
    libopus
    libvpx
    zstd
    xxhash
  ];

  desktopItems = lib.optionals (!isDarwin) [
    (makeDesktopItem {
      name = finalAttrs.pname;
      desktopName = finalAttrs.pname;
      exec = finalAttrs.pname;
      categories = [ "Game" ];
    })
  ];

  postPatch = ''
    substituteInPlace tools/build/build.py \
      --replace-fail 'else "dev"' 'else "${finalAttrs.version}"' \
      --replace-fail '"-l:libstdc++.a", ' ""
  ''
  + lib.optionalString (!isDarwin) ''
    # The upstream setup downloads NVIDIA's redistributable shader tools.
    substituteInPlace sm86/spec/spec.py \
      --replace-fail '    exe.chmod(0o755)' \
        '    exe.chmod(0o755)
        subprocess.run(["${patchelf}/bin/patchelf", "--set-interpreter", "${stdenv.cc.bintools.dynamicLinker}",
                        "--set-rpath", "${
                          lib.makeLibraryPath [
                            stdenv.cc.cc
                            stdenv.cc.libc
                          ]
                        }", str(exe)], check=True)'
  '';

  dontUseNinjaConfigure = true;
  buildPhase = ''
    runHook preBuild
    mkdir -p scratchpad/vma
    ln -s ${lib.getDev vulkan-memory-allocator}/include/vk_mem_alloc.h scratchpad/vma/
    python tools/build/build.py --target ${if isDarwin then "macos" else "linux"} \
      --dist --runtime-only --jobs "$NIX_BUILD_CORES"
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    runtime="$out/libexec/mkw-recomp"
    install -Dm755 build/dist/${if isDarwin then "macos" else "linux"}/mkw "$runtime/mkw"
    mkdir -p "$runtime/setup/python/bin" "$runtime/setup/zig" "$runtime/setup/glslc/bin"
    PYTHONPATH=tools/build python - "$runtime" <<'PY'
    import sys
    from pathlib import Path
    from dist import copy_sources
    from release import APPRUN

    runtime = Path(sys.argv[1])
    copy_sources(runtime / "setup/src")
    (runtime / "AppRun").write_text(
        APPRUN.replace("/mkw-recomp\n", "/${finalAttrs.pname}\n")
    )
    PY
    chmod +x "$runtime/AppRun"
    patchShebangs "$runtime/AppRun"
    ln -s ${zig}/bin/zig "$runtime/setup/zig/zig"
    ln -s ${zig}/lib/zig "$runtime/setup/zig/lib"
    ln -s ${lib.getLib shaderc}/lib "$runtime/setup/glslc/lib"
    for tool in ${lib.getBin shaderc}/bin/glslc ${glslang}/bin/glslangValidator ${spirv-tools}/bin/spirv-* ${spirv-cross}/bin/spirv-cross; do
      ln -s "$tool" "$runtime/setup/glslc/bin/"
    done
    makeWrapper ${python}/bin/python3 "$runtime/setup/python/bin/python3" \
      --prefix PATH : ${
        lib.makeBinPath [
          binutils
          util-linux
        ]
      }
    "$runtime/setup/python/bin/python3" -I "$runtime/setup/src/sm86/spec/spec.py" --help >/dev/null
  ''
  + lib.optionalString (!launcherOnly) ''
    game="$out/share/mkw-recomp"
    dump=( "${gameDump}" )
    if [ -d "${gameDump}" ]; then
      dump=( "${gameDump}"/*.nup )
    fi
    if [ "''${#dump[@]}" -ne 1 ] || [ ! -f "''${dump[0]}" ]; then
      echo "Expected a .nup file or a directory containing one .nup in ${gameDump}" >&2
      exit 1
    fi

    # Stage the exact archives upstream checks before unpacking the shader tools.
    mkdir -p "$game/setup-work/nvidia"
    ${lib.concatMapStringsSep "
" (archive: ''
      cp "${archive}" "$game/setup-work/nvidia/${archive.name}"
    '') cudaTools}
    ${lib.optionalString isDarwin ''export MKW_SM86_SPEC="${sm86Spec}/instructions.json"''}
    if ! "$runtime/setup/python/bin/python3" -I "$runtime/setup/src/tools/prepare/prepare.py" \
      --source "''${dump[0]}" --game "$game" --runtime "$runtime" \
      --port "${finalAttrs.version}" --romfs link --target ${
        if isDarwin then "macos" else "linux"
      }; then
      cat "$game/logs/setup.log" >&2
      exit 1
    fi
    test -s "$game/mkwgame.${if isDarwin then "dylib" else "so"}"
    test -s "$game/spirv/shaders.pack"
    test -s "$game/pipeline-pairs.bin"
    ln -s "''${dump[0]}" "$game/romfs.nup"
    rm -rf "$runtime/setup" "$game/setup-work" "$game/logs" "$game/sm86"
    rm "$runtime/AppRun" "$game/setup.lock" "$game/mkw.ini" "$game/setup-state.json"

    # Keep settings, saves and driver caches writable while sharing the prepared files.
    makeWrapper "$runtime/mkw" "$out/bin/${finalAttrs.pname}" \
      --prefix PATH : ${lib.makeBinPath [ coreutils ]} \
      --set MKW_ROMFS "$game/romfs.nup" \
      ${lib.optionalString isDarwin "--set MKW_SM86_SPEC ${sm86Spec}/instructions.json"} \
      --run '
        set -eu
        prepared="${placeholder "out"}/share/mkw-recomp"
        export MKW_GAME_DIR="''${XDG_DATA_HOME:-$HOME/${
          if isDarwin then "Library/Application Support" else ".local/share"
        }}/mkw-recomp/game"
        mkdir -p "$MKW_GAME_DIR"
        for path in "$prepared"/{exefs,mkwgame.${
          if isDarwin then "dylib" else "so"
        },mkwgame.id,spirv,spirv-renodx,pipeline-pairs.bin,lang,seq_nodes-*.tsv}; do
          if [ -e "$path" ]; then
            ln -sfnT "$path" "$MKW_GAME_DIR/''${path##*/}"
          fi
        done
      '
  ''
  + lib.optionalString launcherOnly ''
    makeWrapper "$runtime/${if isDarwin then "mkw" else "AppRun"}" "$out/bin/${finalAttrs.pname}" \
      --prefix PATH : ${lib.makeBinPath [ coreutils ]} \
      ${lib.optionalString isDarwin "--set MKW_SM86_SPEC ${sm86Spec}/instructions.json"}
  ''
  + ''
    runHook postInstall
  '';

  passthru = lib.optionalAttrs (!launcherOnly) {
    updateScript = writeShellApplication {
      name = "update-mkw-recomp";
      runtimeInputs = [
        nix
        nix-update
      ];
      text = ''
        exec ${python314}/bin/python3 ${./update.py} "$@"
      '';
    };
  };

  meta = {
    description = "Native runtime and local recompilation tools for Mario Kart World";
    homepage = "https://github.com/adriadam10/mkw-recomp";
    license = lib.licenses.mit;
    mainProgram = finalAttrs.pname;
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
      "aarch64-darwin"
    ];
  };
})
