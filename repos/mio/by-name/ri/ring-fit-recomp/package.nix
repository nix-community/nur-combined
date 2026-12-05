{
  lib,
  stdenvNoCC,
  stdenv,
  fetchgit,
  makeWrapper,
  coreutils,
  git,
  uv,
  python312,
  python314,
  clang,
  lld,
  ninja,
  gnumake,
  pkg-config,
  vulkan-headers,
  vulkan-loader,
  sdl3,
  shaderc,
  spirv-tools,
  vulkan-validation-layers,
  opus,
  libvpx,
  zstd,
  dotnet-sdk_10,
  ring-fit,
}:

let
  runtimeDeps = [
    sdl3
    opus
    libvpx
    zstd
    vulkan-loader
    shaderc
    spirv-tools
    vulkan-validation-layers
  ];
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "ring-fit-recomp-build-kit";
  version = "0.1.0-unstable-2026-12-04";

  src = fetchgit {
    url = "https://iris.radicle.network/z4FRkA5XddnK9joFuV57c6Akua4po.git";
    rev = "9a87986404083d065ff8aa21a1aef69f18143ee7";
    hash = "sha256-n8WYSF0RDx0W6Yp93+pM23w0msMEgVSkenSky09q+Z8=";
  };

  dontBuild = true;

  nativeBuildInputs = [ makeWrapper ];
  propagatedBuildInputs = [
    coreutils
    git
    uv
    python312
    python314
    clang
    lld
    ninja
    gnumake
    pkg-config
    stdenv.cc
    vulkan-headers
    dotnet-sdk_10
  ]
  ++ runtimeDeps;

  installPhase = ''
    mkdir -p "$out/share/ring-fit-recomp/source" "$out/bin"
    cp -r . "$out/share/ring-fit-recomp/source"
    cat > "$out/bin/ring-fit-recomp-build" <<'SCRIPT'
    #!/bin/sh
    set -eu
    data="''${XDG_DATA_HOME:-$HOME/.local/share}/ring-fit-recomp"
    if [ ! -e "$data/source" ]; then
      mkdir -p "$data"
      cp -R "${placeholder "out"}/share/ring-fit-recomp/source" "$data/source"
      chmod -R u+w "$data/source"
    fi
    cd "$data/source"
    if [ ! -f config.local.toml ]; then
      cp config.example.toml config.local.toml
      sed -i "s|^base = .*|base = '${ring-fit}/Ring Fit Adventure [01002FF008C24000][v0].nsp'|" config.local.toml
      sed -i "s|^updates = .*|updates = ['${ring-fit}/Ring Fit Adventure [01002FF008C24800][v327680].nsp']|" config.local.toml
      echo "Edit $data/source/config.local.toml to set your console keys (about 60 GB of working space); the base and 1.2.0 update dumps default to the ring-fit package. Then run this command again." >&2
      exit 2
    fi
    if [ ! -x .venv/bin/python ]; then
      uv venv --python ${python312}/bin/python3 .venv
      uv pip install --python .venv/bin/python -r tools/requirements.txt
    fi
    if [ ! -x .venv-py314/bin/python ]; then
      uv venv --python ${python314}/bin/python3 .venv-py314
      uv pip install --python .venv-py314/bin/python -r tools/requirements-py314.txt
    fi
    .venv/bin/python tools/build_hactool.py
    .venv-py314/bin/python tools/extract.py
    .venv/bin/python recomp/gen.py --exefs build/extracted/v120/exefs --out generated/rfa120 --patches recomp/patches-rfa120.txt
    .venv-py314/bin/python tools/make_romfs_patches.py --version rfa120
    .venv/bin/python tools/build_xlate.py
    .venv/bin/python tools/build_game.py --version rfa120
    echo "Built build/rfa120/ringfit. Run it from that directory; the game files remain your local copy."
    SCRIPT
    chmod +x "$out/bin/ring-fit-recomp-build"
    wrapProgram "$out/bin/ring-fit-recomp-build" \
      --prefix PATH : ${lib.makeBinPath finalAttrs.propagatedBuildInputs} \
      --prefix PKG_CONFIG_PATH : ${lib.makeSearchPath "lib/pkgconfig" (map lib.getDev runtimeDeps)} \
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath (map lib.getLib runtimeDeps)}
    cat > "$out/bin/ring-fit-recomp-play" <<'SCRIPT'
    #!/bin/sh
    set -eu
    data="''${XDG_DATA_HOME:-$HOME/.local/share}/ring-fit-recomp"
    exe="$data/source/build/rfa120/ringfit"
    if [ ! -x "$exe" ]; then
      echo "Ring Fit Recomp is not built yet. Run ring-fit-recomp-build first." >&2
      exit 1
    fi
    exec "$exe" "$@"
    SCRIPT
    chmod +x "$out/bin/ring-fit-recomp-play"
    wrapProgram "$out/bin/ring-fit-recomp-play" \
      --prefix LD_LIBRARY_PATH : ${lib.makeLibraryPath (map lib.getLib runtimeDeps)}
  '';

  meta = {
    description = "Build kit for Ring Fit Recomp using your own game dump";
    homepage = "https://radicle.network/nodes/iris.radicle.network/rad%3Az4FRkA5XddnK9joFuV57c6Akua4po";
    license = lib.licenses.mit;
    mainProgram = "ring-fit-recomp-build";
    platforms = [ "x86_64-linux" ];
  };
})
