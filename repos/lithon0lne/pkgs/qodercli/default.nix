{
  lib,
  stdenv,
  fetchzip,
  makeWrapper,
  nodejs,
  nix-update-script,
}:
stdenv.mkDerivation rec {
  pname = "qodercli";
  version = "1.1.102";

  src = fetchzip {
    url = "https://registry.npmjs.org/@qoder-ai/qodercli/-/qodercli-${version}.tgz";
    hash = "sha256-OEj6OAmYxmTaeg0eti1NRgmaR98UxvbgK7mtPus7oNs=";
  };
  nativeBuildInputs = [ makeWrapper ];

  installPhase = ''
    runHook preInstall

    mkdir -p $out/opt
    cp bundle/qodercli.js $out/opt

    mkdir -p $out/bin
    makeWrapper ${lib.getExe nodejs} $out/bin/qodercli \
      --argv0 qodercli \
      --add-flags $out/opt/qodercli.js

    runHook postInstall
  '';

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Command-line AI coding assistant under the Qoder brand";
    homepage = "https://qoder.com/cli";
    license = lib.licenses.asl20;
    platforms = with lib.platforms; linux ++ darwin ++ windows;
  };
}
