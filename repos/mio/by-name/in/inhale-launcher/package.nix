{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  python3,
  makeWrapper,
  clang,
  lld,
  pkg-config,
  ffmpeg-headless,
  vulkan-headers,
  spirv-headers,
  vulkan-memory-allocator,
  vulkan-loader,
  SDL2,
  sdl3,
  xdg-utils,
  nix-update-script,
}:

let
  python = python3.withPackages (ps: [
    ps.lz4
    ps.numpy
    ps.capstone
    ps.unicorn
    ps.zstandard
    ps.fonttools
    ps.pillow
    ps.archspec
    ps.tkinter
  ]);

  buildPath = lib.makeBinPath [
    clang
    lld
    pkg-config
  ];
  runtimeLibPath = lib.makeLibraryPath [
    vulkan-loader
    SDL2
    sdl3
    ffmpeg-headless
  ];
  # The compiler wrapper reads the target-specific variable outside a stdenv shell.
  linkFlagsVar = "NIX_CFLAGS_LINK_${
    builtins.replaceStrings [ "-" ] [ "_" ] stdenvNoCC.hostPlatform.config
  }";
  buildWrapperArgs = ''
    --prefix PATH : "${buildPath}" \
    --set EMSDK "${placeholder "out"}/share/inhale/toolchain" \
    --set PKG_CONFIG_PATH "${lib.getDev ffmpeg-headless}/lib/pkgconfig" \
    --set INHALE_VULKAN_HEADERS "${vulkan-headers}" \
    --set INHALE_SPIRV_HEADERS "${spirv-headers}" \
    --set INHALE_VMA_HEADERS "${vulkan-memory-allocator}" \
    --prefix ${linkFlagsVar} ' ' "-Wl,-rpath,${runtimeLibPath}"
  '';
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "inhale-launcher";
  version = "0.8.2";

  src = fetchFromGitHub {
    owner = "mario-ttide";
    repo = "Inhale";
    tag = "v${finalAttrs.version}";
    hash = "sha256-7Z83j201wr7rjFYmvhiJrSKjwWXlJf7qclKY08mZTAU=";
  };

  nativeBuildInputs = [ makeWrapper ];
  dontConfigure = true;
  dontBuild = true;

  postPatch = ''
    substituteInPlace packaging/gui/inhale_builder.py \
      --replace-fail 'self.cfg.get("game", "")' '""' \
      --replace-fail '        self.show_start()' '        self.show_game()' \
      --replace-fail '("Start over", self.show_start, "left")' '("Start over", self.show_game, "left")' \
      --replace-fail '("Back", self.show_start, "left"), ("Next", self.show_where, "right")' \
                     '("Quit", self.quit_app, "left"), ("Next", self.show_where, "right")'
  '';

  installPhase = ''
    runHook preInstall
    sourceDir="$out/share/inhale/source"
    mkdir -p "$sourceDir" "$out/bin" "$out/share/inhale/toolchain/upstream"
    ln -s ${clang}/bin "$out/share/inhale/toolchain/upstream/bin"
    cp -r . "$sourceDir"
    printf 'v%s\n' "${finalAttrs.version}" > "$sourceDir/VERSION"
    cp packaging/icons/inhale.png "$sourceDir/packaging/gui/inhale.png"

    makeWrapper ${python}/bin/python3 "$out/bin/inhale-python" \
      --add-flags "-I" \
      ${buildWrapperArgs}

    makeWrapper ${python}/bin/python3 "$out/bin/inhale-launcher" \
      --add-flags "-I $sourceDir/packaging/gui/inhale_builder.py" \
      --suffix PATH : "${lib.makeBinPath [ xdg-utils ]}" \
      ${buildWrapperArgs}
    runHook postInstall
  '';

  passthru = {
    inherit runtimeLibPath;
    updateScript = nix-update-script { attrPath = "inhale-launcher"; };
  };

  meta = {
    description = "Build and launch Inhale from a user-selected Kirby and the Forgotten Land dump";
    homepage = "https://github.com/mario-ttide/Inhale";
    license = lib.licenses.gpl3Plus;
    mainProgram = "inhale-launcher";
    platforms = [ "x86_64-linux" ];
  };
})
