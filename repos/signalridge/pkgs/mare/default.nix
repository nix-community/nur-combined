{
  lib,
  stdenv,
  fetchurl,
  git,
  makeBinaryWrapper,
}:

let
  version = "1.2.1";
  sources = {
    x86_64-linux = {
      url = "https://github.com/signalridge/mare/releases/download/v1.2.1/mare-v1.2.1-x86_64-unknown-linux-musl.tar.gz";
      sha256 = "c6121f5576c1c605a70627a5c5af108864adebcfeee7b6f81dba94d5d0ae28b5";
      dir = "mare-v1.2.1-x86_64-unknown-linux-musl";
    };
    aarch64-linux = {
      url = "https://github.com/signalridge/mare/releases/download/v1.2.1/mare-v1.2.1-aarch64-unknown-linux-musl.tar.gz";
      sha256 = "7b66f24eb5cff4fbc3998c67226e609fdf8556ce98a8c2308167cb87270b68ea";
      dir = "mare-v1.2.1-aarch64-unknown-linux-musl";
    };
    x86_64-darwin = {
      url = "https://github.com/signalridge/mare/releases/download/v1.2.1/mare-v1.2.1-x86_64-apple-darwin.tar.gz";
      sha256 = "63901c8481aad34d4e42f15324471b8a3c6daec40c4d15db6a25d00e99878bc7";
      dir = "mare-v1.2.1-x86_64-apple-darwin";
    };
    aarch64-darwin = {
      url = "https://github.com/signalridge/mare/releases/download/v1.2.1/mare-v1.2.1-aarch64-apple-darwin.tar.gz";
      sha256 = "ba6c4de7642d7d98f4f2ea5ff36576f1bba6414fd567e7494f12390cf4d33d22";
      dir = "mare-v1.2.1-aarch64-apple-darwin";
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
