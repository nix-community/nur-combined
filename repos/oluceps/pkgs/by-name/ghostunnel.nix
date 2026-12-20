{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  versionCheckHook,
}:
let
  version = "1.12.0";
  # These releases are built with Go 1.27.5 and go-spiffe 2.10.0.
  releases = {
    x86_64-linux = {
      asset = "ghostunnel-linux-amd64";
      hash = "sha256-JQiHGB8b3ZJ7vbf9awsL6xAQMUUAVFLOXwmmChGFLiY=";
    };
    aarch64-linux = {
      asset = "ghostunnel-linux-arm64";
      hash = "sha256-zXwhGTve1iZfPQ8B6/g9gJfRqpt2cHHrmn97TxGMlPE=";
    };
  };
  release = releases.${stdenv.hostPlatform.system};
in
stdenv.mkDerivation {
  pname = "ghostunnel";
  inherit version;

  src = fetchurl {
    url = "https://github.com/ghostunnel/ghostunnel/releases/download/v${version}/${release.asset}";
    inherit (release) hash;
  };

  strictDeps = true;
  dontUnpack = true;
  nativeBuildInputs = [ autoPatchelfHook ];
  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = stdenv.buildPlatform.canExecute stdenv.hostPlatform;

  installPhase = ''
    runHook preInstall
    install -Dm755 "$src" "$out/bin/ghostunnel"
    runHook postInstall
  '';

  meta = {
    description = "TLS proxy with mutual authentication support";
    homepage = "https://github.com/ghostunnel/ghostunnel";
    changelog = "https://github.com/ghostunnel/ghostunnel/releases/tag/v${version}";
    license = lib.licenses.asl20;
    mainProgram = "ghostunnel";
    platforms = lib.attrNames releases;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
}
