{
  lib,
  stdenv,
  fetchurl,
  git,
  makeBinaryWrapper,
}:

let
  version = "1.1.3";
  sources = {
    x86_64-linux = {
      url = "https://github.com/signalridge/mare/releases/download/v1.1.3/mare-v1.1.3-x86_64-unknown-linux-musl.tar.gz";
      sha256 = "82db5827a99670295e6175de3f1ea72c6a19624308acf7592be217c7a96a18ef";
      dir = "mare-v1.1.3-x86_64-unknown-linux-musl";
    };
    aarch64-linux = {
      url = "https://github.com/signalridge/mare/releases/download/v1.1.3/mare-v1.1.3-aarch64-unknown-linux-musl.tar.gz";
      sha256 = "d985ff919dbfcba0668d454f6ec699973f9f5223263e8802af1e25742b903f06";
      dir = "mare-v1.1.3-aarch64-unknown-linux-musl";
    };
    x86_64-darwin = {
      url = "https://github.com/signalridge/mare/releases/download/v1.1.3/mare-v1.1.3-x86_64-apple-darwin.tar.gz";
      sha256 = "f2cf12b3be29dd5d6089fe7f60392122890ac53c381d20f0b0704ca1253c3ab6";
      dir = "mare-v1.1.3-x86_64-apple-darwin";
    };
    aarch64-darwin = {
      url = "https://github.com/signalridge/mare/releases/download/v1.1.3/mare-v1.1.3-aarch64-apple-darwin.tar.gz";
      sha256 = "802412973a70c0a8e66790cea3b77648b0af8496b4ff0b8e61ec284e190c2bb3";
      dir = "mare-v1.1.3-aarch64-apple-darwin";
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
