{
  lib,
  stdenvNoCC,
  python3,
  shaderc,
  src,
  version,
  sm86Spec,
  rustAccel,
  runtimeOnly,
  gameDump,
}:

let
  buildPython = python3.withPackages (ps: [
    ps.lz4
    ps.numpy
  ]);
in
stdenvNoCC.mkDerivation {
  pname = "kar-recomp-shaders";
  inherit src version;

  nativeBuildInputs = [
    buildPython
    shaderc.bin
  ];

  dontConfigure = true;

  buildPhase = ''
    runHook preBuild

    export OPENBLAS_NUM_THREADS=1

    # Expose the Rust SM86 accelerator so translate.py runs at full speed (~7x faster).
    mkdir -p build/rust
    ln -s ${rustAccel}/lib/ns2_sm86.so build/rust/ns2_sm86.so

    # Place glslc and libshaderc_shared.so.1 in a matching bin/ + lib/ layout so
    # tools/shaders/shaderc_lib.py loads libshaderc in-process instead of spawning glslc per shader.
    mkdir -p shaderc-bin/bin shaderc-bin/lib
    ln -s ${shaderc.bin}/bin/glslc shaderc-bin/bin/glslc
    ln -s ${shaderc.lib}/lib/libshaderc_shared.so.1 shaderc-bin/lib/libshaderc_shared.so.1

    romfs_src=$(python3 ${./resolve-dump.py} \
      --root "$PWD" \
      --src "${gameDump}" \
      --runtime "${runtimeOnly}/bin/kar" \
      --unpack-dir "$PWD/nx-unpack" \
      --print-romfs)

    python3 tools/shaders/extract_title.py \
      --romfs "$romfs_src" \
      --out "$PWD/build/shaders"

    python3 tools/shaders/pipeline_pairs.py \
      --shaders "$PWD/build/shaders" \
      --out "$PWD/build/pipeline-pairs.bin"

    # Match upstream translate.py's half-core default to stay well within RAM limits.
    shader_jobs=$(( NIX_BUILD_CORES > 1 ? NIX_BUILD_CORES / 2 : 1 ))
    python3 tools/shaders/translate.py \
      --shaders "$PWD/build/shaders" \
      --out "$PWD/build/spirv" \
      --spec "${sm86Spec}/instructions.json" \
      --glslc "$PWD/shaderc-bin/bin/glslc" \
      --no-validate \
      --jobs "$shader_jobs"

    python3 tools/shaders/pack.py --dir "$PWD/build/spirv"

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/spirv"
    install -Dm644 build/spirv/shaders.pack "$out/spirv/shaders.pack"
    install -Dm644 build/pipeline-pairs.bin "$out/pipeline-pairs.bin"
    if [ -f build/spirv/failed.tsv ]; then
      install -Dm644 build/spirv/failed.tsv "$out/failed.tsv"
    fi

    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
        runHook preInstallCheck
        python3 -c "
    import struct
    from pathlib import Path

    pack = Path('$out/spirv/shaders.pack').read_bytes()
    assert pack[:8] == b'MKWSPK1\x00', f'bad shaders.pack magic: {pack[:8]!r}'
    ver, count = struct.unpack_from('<II', pack, 8)
    assert ver == 1 and count > 19000, f'unexpected shaders.pack header: ver={ver}, count={count}'

    pairs = Path('$out/pipeline-pairs.bin').read_bytes()
    assert pairs[:8] == b'MKW_PAIR', f'bad pipeline-pairs.bin magic: {pairs[:8]!r}'
    pver, pcount = struct.unpack_from('<II', pairs, 8)
    assert pver == 3 and pcount > 0, f'unexpected pipeline-pairs.bin header: ver={pver}, count={pcount}'

    print(f'verified shaders.pack ({count} programs) and pipeline-pairs.bin ({pcount} pairs)')
    "
        runHook postInstallCheck
  '';

  meta = {
    description = "Offline-translated SPIR-V shaders and pipeline pairs for kar-recomp";
    homepage = "https://gitlab.com/gooner-team/kar-recomp";
    license = lib.licenses.mit;
    platforms = [ "x86_64-linux" ];
  };
}
