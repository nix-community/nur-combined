{
  lib,
  buildGoModule,
  buildNpmPackage,
  fetchFromGitHub,
  nodejs,
  nix-update-script,
  rsync,
  writeShellApplication,
}:

let
  version = "0.7.0-unstable-2026-12-02";
  src = fetchFromGitHub {
    owner = "BaaRai";
    repo = "ARTEX";
    rev = "8f91643b786eadbdd160a6298e13215b8943b9c8";
    hash = "sha256-aqDuZT3MFLMpAzj0MYKGpCe9DA2irPdTlxSrf+l104A=";
  };
  web = buildNpmPackage {
    pname = "artex-web";
    inherit version src;
    sourceRoot = "source/web";
    npmDepsHash = "sha256-AqYmi2pEVcbhAk/ICWdHxCOikHgsxdwhy5XTzFWNR0c=";
    postPatch = ''
      substituteInPlace package.json --replace-fail \
        '"build:static": "NEXT_EXPORT=1 next build"' \
        '"build:static": "NEXT_EXPORT=1 next build --webpack"'
    '';
    nativeBuildInputs = [ nodejs ];
    npmBuildScript = "build:static";
    installPhase = ''
      mkdir -p $out
      cp -r out $out/
    '';
    meta = {
      platforms = lib.platforms.unix;
    };
  };
in
buildGoModule {
  pname = "artex";
  inherit version src;
  vendorHash = "sha256-CZjFa/aYH4xQyJJD5Xy0+reY87z3lUEwS+TzXvm2akQ=";
  nativeBuildInputs = [
    nodejs
    rsync
  ];
  preBuild = ''
    mkdir -p server/webui/dist
    cp -r ${web}/out/. server/webui/dist/
  '';
  buildPhase = ''
    runHook preBuild
    ARTEX_SKIP_FRONTEND=1 ARTEX_SKIP_NPM_CI=1 ARTEX_COMPRESS=off \
      ARTEX_OUTPUT=$TMPDIR/artex ARTEX_BUILD_VERSION=${version} \
      ARTEX_REVISION=8f91643b786eadbdd160a6298e13215b8943b9c8 \
      bash ./build.sh --target "$(go env GOOS)/$(go env GOARCH)"
    runHook postBuild
  '';
  installPhase = ''
    install -Dm755 $TMPDIR/artex $out/bin/artex
  '';
  passthru.updateScript = writeShellApplication {
    name = "update-artex";
    text = ''
      export UPDATE_NIX_ATTR_PATH="artex"
      exec ${lib.escapeShellArgs (nix-update-script { })} "$@"
    '';
  };
  meta = {
    description = "Self-hosted multi-agent penetration testing platform";
    homepage = "https://github.com/BaaRai/ARTEX";
    license = lib.licenses.agpl3Plus;
    mainProgram = "artex";
    platforms = lib.platforms.unix;
  };
}
