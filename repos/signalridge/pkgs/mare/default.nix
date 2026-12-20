{
  lib,
  stdenv,
  fetchurl,
  git,
  makeBinaryWrapper,
}:

let
  version = "1.2.2";
  sources = {
    x86_64-linux = {
      url = "https://github.com/signalridge/mare/releases/download/v1.2.2/mare-v1.2.2-x86_64-unknown-linux-musl.tar.gz";
      sha256 = "c09abb6f2dd7f4028af294533a9fd166c283b7370a8332cb30273e171157419e";
      dir = "mare-v1.2.2-x86_64-unknown-linux-musl";
    };
    aarch64-linux = {
      url = "https://github.com/signalridge/mare/releases/download/v1.2.2/mare-v1.2.2-aarch64-unknown-linux-musl.tar.gz";
      sha256 = "b6c283a1b8e19dfdf952b4c940736da64e0ca246a803b88a52b9260c72b81c36";
      dir = "mare-v1.2.2-aarch64-unknown-linux-musl";
    };
    x86_64-darwin = {
      url = "https://github.com/signalridge/mare/releases/download/v1.2.2/mare-v1.2.2-x86_64-apple-darwin.tar.gz";
      sha256 = "a71e46864c6ef386be103b73c3f7d2eac4d7304ff77e6e9938a0ea40625a8bc2";
      dir = "mare-v1.2.2-x86_64-apple-darwin";
    };
    aarch64-darwin = {
      url = "https://github.com/signalridge/mare/releases/download/v1.2.2/mare-v1.2.2-aarch64-apple-darwin.tar.gz";
      sha256 = "5c025a213cd55adb049d216323486a678d4b249d9cbbe1e36cc1168de20ecaa2";
      dir = "mare-v1.2.2-aarch64-apple-darwin";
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
