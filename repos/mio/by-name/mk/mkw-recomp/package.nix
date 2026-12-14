{
  lib,
  stdenv,
  fetchFromGitHub,
  fetchurl,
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
}:

let
  python = python314.withPackages (ps: [
    ps.fonttools
    ps.lz4
    ps.numpy
  ]);

  # Refresh these archives from upstream's sm86/spec/spec.py through the updater.
  cudaHost = if stdenv.hostPlatform.isAarch64 then "linux-aarch64" else "linux";
  cudaPins = builtins.fromJSON (builtins.readFile ./cuda-pins.json);
  cudaTools = lib.mapAttrsToList (
    _:
    { path, hash }:
    fetchurl {
      url = "https://developer.download.nvidia.com/compute/cuda/redist/${path}";
      inherit hash;
    }
  ) cudaPins.${cudaHost};
in
llvmPackages.stdenv.mkDerivation (finalAttrs: {
  pname = if launcherOnly then "mkw-recomp-launcher" else "mkw-recomp";
  version = "0.1.25";

  src = fetchFromGitHub {
    owner = "adriadam10";
    repo = "mkw-recomp";
    tag = "v${finalAttrs.version}";
    hash = "sha256-jPOoqWLXY+a43eWPPSE0R62y86EP9GfLA2OvvpEyT5c=";
  };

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

  desktopItems = [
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
    python tools/build/build.py --dist --runtime-only --jobs "$NIX_BUILD_CORES"
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    runtime="$out/libexec/mkw-recomp"
    install -Dm755 build/dist/linux/mkw "$runtime/mkw"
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
    if ! "$runtime/setup/python/bin/python3" -I "$runtime/setup/src/tools/prepare/prepare.py" \
      --source "''${dump[0]}" --game "$game" --runtime "$runtime" \
      --port "${finalAttrs.version}" --romfs link; then
      cat "$game/logs/setup.log" >&2
      exit 1
    fi
    test -s "$game/mkwgame.so"
    test -s "$game/spirv/shaders.pack"
    test -s "$game/pipeline-pairs.bin"
    ln -s "''${dump[0]}" "$game/romfs.nup"
    rm -r "$runtime/setup" "$game/setup-work" "$game/logs" "$game/sm86"
    rm "$runtime/AppRun" "$game/setup.lock" "$game/mkw.ini" "$game/setup-state.json"

    # Keep settings, saves and driver caches writable while sharing the prepared files.
    makeWrapper "$runtime/mkw" "$out/bin/${finalAttrs.pname}" \
      --prefix PATH : ${lib.makeBinPath [ coreutils ]} \
      --set MKW_ROMFS "$game/romfs.nup" \
      --run '
        set -eu
        prepared="${placeholder "out"}/share/mkw-recomp"
        export MKW_GAME_DIR="''${XDG_DATA_HOME:-$HOME/.local/share}/mkw-recomp/game"
        mkdir -p "$MKW_GAME_DIR"
        for path in "$prepared"/{exefs,mkwgame.so,mkwgame.id,spirv,spirv-renodx,pipeline-pairs.bin,lang,seq_nodes-*.tsv}; do
          if [ -e "$path" ]; then
            ln -sfnT "$path" "$MKW_GAME_DIR/''${path##*/}"
          fi
        done
      '
  ''
  + lib.optionalString launcherOnly ''
    makeWrapper "$runtime/AppRun" "$out/bin/${finalAttrs.pname}" \
      --prefix PATH : ${lib.makeBinPath [ coreutils ]}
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
    ];
  };
})
