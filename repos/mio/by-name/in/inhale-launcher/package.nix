{
  lib,
  stdenvNoCC,
  rustPlatform,
  fetchFromGitHub,
  fetchurl,
  makeBinaryWrapper,
  runtimeShell,
  zstd,
  clang,
  lld,
  cargo,
  rustc,
  llvm,
  pkg-config,
  glslang,
  ffmpeg-headless,
  vulkan-headers,
  spirv-headers,
  vulkan-memory-allocator,
  vulkan-loader,
  SDL2,
  sdl3,
}:

let
  version = "0.9.1";
  src = fetchFromGitHub {
    owner = "mario-ttide";
    repo = "Inhale";
    tag = "v${version}";
    hash = "sha256-jixccnC3xEoC87mFiKmetHFmqV6l7dcLccURvOTwArs=";
  };

  cargoDeps = rustPlatform.importCargoLock { lockFile = "${src}/Cargo.lock"; };

  # Inhale's tools.lock pins shaderc's static combined library (the source release's vendored
  # CMake build); use the same archive the builder expects instead of nixpkgs's split build.
  shadercStatic = stdenvNoCC.mkDerivation {
    pname = "inhale-shaderc-static";
    version = "0.10.1";
    src = fetchurl {
      url = "https://git-cdn.magicbean.dev/api/packages/MagicBeanDev/generic/shaderc-linux-x64/0.10.1/4455abe5b4dc38bdb704444972d975eb0e2d27262d224b5732f4e4db914d70a4-shaderc.tar.zst";
      hash = "sha256-RFWr5bTcOL23BERJctl16w4tJyYtIktXMvTk25FNcKQ=";
    };
    nativeBuildInputs = [ zstd ];
    unpackPhase = ''
      tar --zstd -xf "$src"
    '';
    installPhase = ''
      mkdir -p "$out"
      cp -r . "$out/"
    '';
    dontFixup = true;
  };

  buildPath = lib.makeBinPath [
    pkg-config
    cargo
    rustc
    llvm
    clang
    lld
  ];
  runtimeLibPath = lib.makeLibraryPath [
    vulkan-loader
    SDL2
    sdl3
    ffmpeg-headless
  ];
  linkFlagsVar = "NIX_CFLAGS_LINK_${
    builtins.replaceStrings [ "-" ] [ "_" ] stdenvNoCC.hostPlatform.config
  }";
in
rustPlatform.buildRustPackage {
  pname = "inhale-launcher";
  inherit version src cargoDeps;

  patches = [
    ./0001-game-dir-env.patch
    ./0002-projectdodo-key-layout.patch
  ];

  cargoBuildFlags = [
    "--package"
    "inhale-builder"
    "--bin"
    "inhale-builder"
  ];
  doCheck = false;
  auditable = false;

  env = {
    INHALE_GLSLANG = "${glslang}/bin/glslang";
    INHALE_REQUIRE_SHADERS = "1";
    SHADERC_LIB_DIR = "${shadercStatic}/lib";
  };

  nativeBuildInputs = [
    makeBinaryWrapper
    glslang
  ];

  postInstall = ''
    sourceDir="$out/share/inhale/source"
    toolchainDir="$out/share/inhale/toolchain"
    mkdir -p "$sourceDir" "$out/libexec/inhale" "$toolchainDir/llvm/bin"

    # The source tree, with the generated shaders and without cargo's build outputs.
    tar --exclude=./target --exclude=./cargo-vendor-dir --exclude=./.cargo -cf - . | tar -xf - -C "$sourceDir"
    printf 'v%s\n' "${version}" > "$sourceDir/VERSION"
    mkdir -p "$sourceDir/.cargo"
    cat > "$sourceDir/.cargo/config.toml" <<EOF
    [source.crates-io]
    replace-with = "vendored-sources"

    [source.vendored-sources]
    directory = "${cargoDeps}"

    [net]
    offline = true
    EOF

    ln -s ${clang}/bin/clang "$toolchainDir/llvm/bin/clang"
    ln -s ${clang}/bin/clang++ "$toolchainDir/llvm/bin/clang++"
    ln -s ${lld}/bin/ld.lld "$toolchainDir/llvm/bin/ld.lld"
    ln -s ${lld}/bin/lld "$toolchainDir/llvm/bin/lld"
    ln -s ${llvm}/bin/llvm-ar "$toolchainDir/llvm/bin/llvm-ar"
    ln -s ${llvm}/bin/llvm-nm "$toolchainDir/llvm/bin/llvm-nm"

    mv "$out/bin/inhale-builder" "$out/libexec/inhale/inhale-builder"

    makeBinaryWrapper "$out/libexec/inhale/inhale-builder" "$out/bin/inhale-builder" \
      --prefix PATH : "${buildPath}" \
      --prefix LD_LIBRARY_PATH : "${runtimeLibPath}" \
      --set INHALE_ROOT "$sourceDir" \
      --set INHALE_LLVM "$toolchainDir/llvm" \
      --set INHALE_GLSLANG "${glslang}/bin/glslang" \
      --set INHALE_SHADERC "${shadercStatic}" \
      --set SHADERC_LIB_DIR "${shadercStatic}/lib" \
      --set INHALE_CARGO "${cargo}/bin/cargo" \
      --set RUSTC "${rustc}/bin/rustc" \
      --set CC "${clang}/bin/clang" \
      --set CXX "${clang}/bin/clang++" \
      --set CC_x86_64_unknown_linux_gnu "${clang}/bin/clang" \
      --set CXX_x86_64_unknown_linux_gnu "${clang}/bin/clang++" \
      --set AR_x86_64_unknown_linux_gnu "${llvm}/bin/llvm-ar" \
      --set INHALE_SDL2 "${SDL2}/lib" \
      --set INHALE_VULKAN_HEADERS "${vulkan-headers}" \
      --set INHALE_SPIRV_HEADERS "${spirv-headers}" \
      --set INHALE_VMA_HEADERS "${vulkan-memory-allocator}" \
      --set INHALE_VERSION "v${version}" \
      --set PKG_CONFIG_PATH "${lib.getDev ffmpeg-headless}/lib/pkgconfig" \
      --set CARGO_NET_OFFLINE "true" \
      --prefix "${linkFlagsVar}" " " "-Wl,-rpath,${runtimeLibPath}"

    cat > "$out/bin/inhale-launcher" <<'EOF'
    #!${runtimeShell}
    if [ "''${1-}" = "--cli" ]; then
      shift
      exec "${placeholder "out"}/bin/inhale-builder" "$@"
    fi
    exec "${placeholder "out"}/bin/inhale-builder" --profile "''${XDG_CONFIG_HOME:-$HOME/.config}/Inhale" "$@"
    EOF
    chmod +x "$out/bin/inhale-launcher"
  '';

  passthru = {
    inherit runtimeLibPath;
    updateScript = ./update.sh;
  };

  meta = {
    description = "Build and launch Inhale from a user-selected Kirby and the Forgotten Land dump";
    homepage = "https://github.com/mario-ttide/Inhale";
    license = lib.licenses.gpl3Plus;
    mainProgram = "inhale-launcher";
    platforms = [ "x86_64-linux" ];
  };
}
