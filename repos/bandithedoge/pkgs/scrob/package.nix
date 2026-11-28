{
  lib,
  nix-update-script,
  stdenv,
  fetchFromGitea,
  zig_0_16,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "scrob";
  version = "0.3.3";
  src = fetchFromGitea {
    domain = "codeberg.org";
    owner = "bandithedoge";
    repo = "scrob";
    tag = "v${finalAttrs.version}";
    hash = "sha256-ydZEBV0nMLMGneaGZgfvluIId84d/PIxwzVvOscp7P0=";
  };

  nativeBuildInputs = [
    zig_0_16
  ];

  zigDeps = zig_0_16.fetchDeps {
    inherit (finalAttrs) pname version src;
    hash = "sha256-GRyzZWJMYaVkhYDkaW4BQA7/EBbLVrqsPkQtjVGvLqM=";
  };

  zigBuildFlags = [ "--release=fast" ];

  postConfigure = ''
    ln -s ${finalAttrs.zigDeps} "$ZIG_GLOBAL_CACHE_DIR/p"
  '';

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Lightweight, standalone scrobbling daemon for MPD";
    homepage = "https://codeberg.org/bandithedoge/scrob";
    license = lib.licenses.gpl3Plus;
    platforms = lib.platforms.unix;
    mainProgram = "scrob";
    maintainers = [ lib.maintainers.bandithedoge ];
  };
})
