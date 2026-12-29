{
  lib,
  nix-update-script,
  stdenv,
  fetchFromGitea,
  zig_0_17,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "scrob";
  version = "0.4.0";
  src = fetchFromGitea {
    domain = "codeberg.org";
    owner = "bandithedoge";
    repo = "scrob";
    tag = "v${finalAttrs.version}";
    hash = "sha256-UcjjCkpWGt8g732hWXb5AO+kvIEYhwnWBHpCQj4HXOc=";
  };

  nativeBuildInputs = [
    zig_0_17
  ];

  zigDeps = zig_0_17.fetchDeps {
    inherit (finalAttrs) pname version src;
    hash = "sha256-+zLZ3cjtcutgcGrjy3BH/4iCs30GLDd2URRqa3eVyrQ=";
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
