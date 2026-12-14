{
  lib,
  stdenv,
  fetchFromGitHub,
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
  nix-update-script,
}:

let
  python = python314.withPackages (ps: [
    ps.fonttools
    ps.lz4
    ps.numpy
  ]);
in
llvmPackages.stdenv.mkDerivation (finalAttrs: {
  pname = "mkw-recomp";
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
      name = "mkw-recomp";
      desktopName = "mkw-recomp";
      exec = "mkw-recomp";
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
    (runtime / "AppRun").write_text(APPRUN)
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
    makeWrapper "$runtime/AppRun" "$out/bin/mkw-recomp" \
      --prefix PATH : ${lib.makeBinPath [ coreutils ]}
    "$runtime/setup/python/bin/python3" -I "$runtime/setup/src/sm86/spec/spec.py" --help >/dev/null
    runHook postInstall
  '';

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Native runtime and local recompilation tools for Mario Kart World";
    homepage = "https://github.com/adriadam10/mkw-recomp";
    license = lib.licenses.mit;
    mainProgram = "mkw-recomp";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
  };
})
