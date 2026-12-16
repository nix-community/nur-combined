{
  lib,
  melpaBuild,
  fetchFromGitHub,
  rustPlatform,
  stdenv,
}:

let
  moduleExt = if stdenv.hostPlatform.isWindows then ".dll" else ".so";
  libraryExt = stdenv.hostPlatform.extensions.sharedLibrary;

  mkModule =
    {
      pname,
      version,
      src,
    }:
    rustPlatform.buildRustPackage {
      inherit pname version src;
      cargoHash = "sha256-zBEhm3uLWwYm9IaJcCZGceKrnBr8ern31g6zQObf3NE=";
    };
in
melpaBuild (finalAttrs: {
  pname = "yml";
  version = "0.1.5";

  src = fetchFromGitHub {
    owner = "isamert";
    repo = "yml.el";
    tag = "v${finalAttrs.version}";
    hash = "sha256-a+aV3xF7t8B8U/nh3WrvBVXHdNCV5ZAUcFdr1trTohQ=";
  };

  passthru.module = mkModule {
    pname = "${finalAttrs.pname}-core";
    inherit (finalAttrs) version src;
  };

  preBuild = ''
    install ${finalAttrs.finalPackage.module}/lib/libyml${libraryExt} "yml-core${moduleExt}"
  '';

  files = ''(:defaults "yml-core${moduleExt}")'';

  meta = {
    homepage = "https://github.com/isamert/yml.el";
    description = "Fast YAML parser and serializer using a Rust dynamic module";
    license = lib.licenses.gpl3Plus;
    maintainers = with lib.maintainers; [ nagy ];
  };
})
