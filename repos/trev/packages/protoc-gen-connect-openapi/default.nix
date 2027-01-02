{
  lib,
  buildGoModule,
  fetchFromGitHub,
  stdenvNoCC,
  buf,
  cacert,
  nix-update-script,
}:

buildGoModule (finalAttrs: {
  pname = "protoc-gen-connect-openapi";
  version = "0.31.0";

  src = fetchFromGitHub {
    owner = "sudorandom";
    repo = "protoc-gen-connect-openapi";
    tag = "v${finalAttrs.version}";
    hash = "sha256-FRqg/izqKZ4NhkdRGyJH8U9mmHCiL1jo/Fud8NeapEM=";
  };

  # vacuum is upstream's linter, and its html-report embeds built files that
  # its module doesn't ship, so vendoring it fails
  postPatch = ''
    go mod edit -droptool github.com/daveshanley/vacuum
  '';

  vendorHash = "sha256-p45fOZcQnoKODai+HM/vpAlpnXK7EEXPJZKmCXWEOfk=";

  nativeCheckInputs = [ buf ];

  # the converter's tests run against an image of their protos, which import
  # modules from the Buf Schema Registry
  preCheck = ''
    export BUF_CACHE_DIR="$TMPDIR/buf-cache"
    cp --recursive --no-preserve=mode ${finalAttrs.passthru.bufModules} "$BUF_CACHE_DIR"
    (cd internal/converter/testdata && HOME="$TMPDIR" buf build --output fileset.binpb)
  '';

  # the modules that the protos' buf.lock pins, rather than the image, which
  # changes with the version of buf
  passthru.bufModules = stdenvNoCC.mkDerivation {
    name = "${finalAttrs.pname}-${finalAttrs.version}-buf-modules";
    inherit (finalAttrs) src;

    nativeBuildInputs = [
      buf
      cacert
    ];

    buildPhase = ''
      runHook preBuild

      cd internal/converter/testdata
      export BUF_CACHE_DIR="$TMPDIR/buf-cache"
      HOME="$TMPDIR" buf build --output /dev/null
      mkdir -p "$out/v3"
      cp --recursive "$BUF_CACHE_DIR/v3/modules" "$out/v3/"

      runHook postBuild
    '';

    dontInstall = true;
    dontFixup = true;

    outputHashMode = "recursive";
    outputHash = "sha256-3iW1OSw9ZIW+IXN8GQ8cjJdG72U0cIA0Z7Iq0RO+jbI=";
  };

  passthru.updateScript = nix-update-script {
    extraArgs = [
      "--custom-dep=bufModules"
      "--commit"
      finalAttrs.pname
    ];
  };

  meta = {
    description = "Protobuf plugin for generating OpenAPI specs matching the Connect RPC interface";
    mainProgram = "protoc-gen-connect-openapi";
    homepage = "https://github.com/sudorandom/protoc-gen-connect-openapi";
    changelog = "https://github.com/sudorandom/protoc-gen-connect-openapi/releases/tag/${finalAttrs.src.tag}";
    license = lib.licenses.mit;
    platforms = lib.platforms.all;
  };
})
