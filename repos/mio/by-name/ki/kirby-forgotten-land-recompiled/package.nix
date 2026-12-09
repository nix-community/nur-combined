{
  lib,
  coreutils,
  fetchFromGitHub,
  ffmpeg-headless,
  gcc,
  llvmPackages,
  makeWrapper,
  miniz,
  nix-update-script,
  pkg-config,
  python3,
  sdl3,
  shaderc,
  vulkan-headers,
  vulkan-loader,
  vulkan-memory-allocator,
  zstd,
}:

let
  pname = "kirby-forgotten-land-recompiled";
  stdenv = llvmPackages.stdenv;
  generatorPython = python3.withPackages (ps: [
    ps.capstone
    ps.lz4
    ps.unicorn
  ]);

  runtimeLibraries = [
    ffmpeg-headless
    miniz
    sdl3
    shaderc
    vulkan-loader
    zstd
    gcc.cc.lib
  ];

in
stdenv.mkDerivation (finalAttrs: {
  inherit pname;
  version = "0.5.0";

  src = fetchFromGitHub {
    owner = "scarxity";
    repo = pname;
    tag = "v${finalAttrs.version}";
    hash = "sha256-XcYSc4wt/rW+EwNN8hrIzx2xF43/vXfe4ogH1iPjz6Y=";
  };

  patches = [ ./linux-nix.patch ];

  nativeBuildInputs = [
    llvmPackages.lld
    makeWrapper
    pkg-config
  ];

  buildInputs = runtimeLibraries ++ [
    vulkan-headers
    vulkan-memory-allocator
  ];

  postPatch = ''
    patchShebangs tools/linux/AppRun
  '';

  dontConfigure = true;
  enableParallelBuilding = true;
  makeFlags = [
    "ZSTD=-lzstd"
    "MINIZ_LIBS=-lminiz"
    "LINUX_LDFLAGS=-Wl,-rpath,${lib.makeLibraryPath runtimeLibraries}"
    "B=build"
  ];
  buildFlags = [ "build/ForgottenLandRecomp" ];

  installPhase = ''
    runHook preInstall

    app="$out/libexec/${pname}"
    runtime="$app/usr/bin"
    install -Dm755 build/ForgottenLandRecomp "$runtime/ForgottenLandRecomp"
    install -Dm755 tools/linux/AppRun "$app/AppRun"
    install -Dm644 docs/icon/icon_1024.png "$runtime/icon.png"
    install -t "$runtime" -m644 third_party/fonts/{Baloo2/Baloo2-SemiBold,DejaVu/DejaVuSans,DejaVu/DejaVuSans-Bold}.ttf

    mkdir "$runtime/gamelib-src"
    install -t "$runtime/gamelib-src" -m644 runtime/{cpu,simd,simd_fp,gamelib}.h \
      tools/gamelib_entry.c runtime/hle/hle_symbols.txt

    # Keep the source layout so game_addresses.py can read its version tables.
    generator="$out/share/${pname}/generator"
    mkdir -p "$generator/tools" "$generator/runtime"
    install -t "$generator/tools" -m644 tools/{gen,analyze,chunk_bounds,game_addresses,lifter,nso,patches,simd_c}.py
    cp -r runtime/game_addresses "$generator/runtime/"
    makeWrapper ${lib.getExe generatorPython} "$runtime/lasgen/lasgen" \
      --add-flags "$generator/tools/gen.py"

    makeWrapper "$app/AppRun" "$out/bin/${pname}" \
      --prefix PATH : ${lib.makeBinPath [ coreutils ]} \
      --set-default LARECOMP_CC ${stdenv.cc}/bin/clang

    install -Dm644 docs/icon/icon_1024.png "$out/share/icons/hicolor/1024x1024/apps/ForgottenLand.png"
    install -Dm644 tools/linux/ForgottenLand.desktop "$out/share/applications/${pname}.desktop"
    substituteInPlace "$out/share/applications/${pname}.desktop" --replace-fail __EXE__ "${pname}"

    licenses="$out/share/licenses/${pname}"
    install -Dm644 LICENSE "$licenses/LICENSE"
    install -m644 LICENSE-LASRecomp "$licenses/"
    install -m644 third_party/fonts/Baloo2/OFL.txt "$licenses/Baloo2.txt"
    install -m644 third_party/fonts/DejaVu/LICENSE "$licenses/DejaVu.txt"
    for component in imgui ryujinx smaa; do
      install -m644 "third_party/$component/LICENSE.txt" "$licenses/$component.txt"
    done

    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck

    # The generator runs from the read-only store; keep its bytecode out of $out.
    export PYTHONDONTWRITEBYTECODE=1
    unset LARECOMP_DATA_ROOT
    export XDG_DATA_HOME="$TMPDIR/kirby-data"
    # An extracted/ directory in the caller's working directory would select developer mode.
    mkdir -p "$TMPDIR/kirby-launch/extracted"
    pushd "$TMPDIR/kirby-launch"
    exe="$out/bin/${pname}"
    status=0
    "$exe" >launch.log 2>&1 || status=$?
    test "$status" -eq 2
    grep -F "${pname} --prepare" launch.log
    test "$("$exe" --status)" = none
    test -d "$XDG_DATA_HOME/ForgottenLandRecomp"
    popd

    "$out/libexec/${pname}/usr/bin/lasgen/lasgen" --help

    runHook postInstallCheck
  '';

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Linux runtime and setup tools for Kirby and the Forgotten Land Recompiled";
    homepage = "https://github.com/scarxity/kirby-forgotten-land-recompiled";
    license = lib.licenses.mit;
    mainProgram = pname;
    platforms = [ "x86_64-linux" ];
  };
})
