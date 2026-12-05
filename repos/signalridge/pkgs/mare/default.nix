{
  lib,
  stdenv,
  fetchurl,
  git,
  makeBinaryWrapper,
}:

let
  version = "1.1.0";
  sources = {
    x86_64-linux = {
      url = "https://github.com/signalridge/mare/releases/download/v1.1.0/mare-v1.1.0-x86_64-unknown-linux-musl.tar.gz";
      sha256 = "7d2b84c5d5aaa0349b957e1d3a3fec92b79ed8217500bf8af0c23c5876743ce8";
      dir = "mare-v1.1.0-x86_64-unknown-linux-musl";
    };
    aarch64-linux = {
      url = "https://github.com/signalridge/mare/releases/download/v1.1.0/mare-v1.1.0-aarch64-unknown-linux-musl.tar.gz";
      sha256 = "3809b6b05d62f4bb56d00c6a558f7b8894d3950226c632a5da5b9f412eb9ee96";
      dir = "mare-v1.1.0-aarch64-unknown-linux-musl";
    };
    x86_64-darwin = {
      url = "https://github.com/signalridge/mare/releases/download/v1.1.0/mare-v1.1.0-x86_64-apple-darwin.tar.gz";
      sha256 = "462f10b6112a8a979308e3e76e8d00deb1459a9b5da54094de8e2d6848774984";
      dir = "mare-v1.1.0-x86_64-apple-darwin";
    };
    aarch64-darwin = {
      url = "https://github.com/signalridge/mare/releases/download/v1.1.0/mare-v1.1.0-aarch64-apple-darwin.tar.gz";
      sha256 = "d5fee88f595c7b376942d54a11ee868916f1f06e9aa9ce7dbf11d608237b956e";
      dir = "mare-v1.1.0-aarch64-apple-darwin";
    };
  };
  srcInfo = sources.${stdenv.hostPlatform.system} or (throw "Unsupported system: ${stdenv.hostPlatform.system}");
in
stdenv.mkDerivation {
  pname = "mare";
  inherit version;

  src = fetchurl {
    inherit (srcInfo) url sha256;
  };

  sourceRoot = srcInfo.dir;
  dontBuild = true;
  dontConfigure = true;

  nativeBuildInputs = [ makeBinaryWrapper ];

  installPhase = ''
    runHook preInstall
    install -Dm755 mare "$out/bin/mare"
    wrapProgram "$out/bin/mare" \
      --suffix PATH : ${lib.makeBinPath [ git ]}
    install -Dm644 LICENSE "$out/share/licenses/mare/LICENSE"
    install -Dm644 THIRD_PARTY_NOTICES.md "$out/share/licenses/mare/THIRD_PARTY_NOTICES.md"
    install -Dm644 licenses/cordis-LICENSE "$out/share/licenses/mare/cordis-LICENSE"
    install -Dm644 licenses/RUST-THIRD-PARTY-NOTICES.txt "$out/share/licenses/mare/RUST-THIRD-PARTY-NOTICES.txt"
    install -Dm644 README.md "$out/share/doc/mare/README.md"
    mkdir -p "$out/share/mare"
    cp -r types "$out/share/mare/types"
    runHook postInstall
  '';

  meta = with lib; {
    description = "Hyperextensible AI coding agent harness (Rust core, Lua 5.5 plugins)";
    homepage = "https://github.com/signalridge/mare";
    license = licenses.asl20;
    maintainers = [ ];
    platforms = builtins.attrNames sources;
    mainProgram = "mare";
  };
}
