{
  lib,
  stdenv,
  fetchurl,
  git,
  makeBinaryWrapper,
}:

let
  version = "1.3.0";
  sources = {
    x86_64-linux = {
      url = "https://github.com/signalridge/mare/releases/download/v1.3.0/mare-v1.3.0-x86_64-unknown-linux-musl.tar.gz";
      sha256 = "45106f788c1bd10f4df67dee0b5b4fd71cfb56990f32ece75e1f1ae5f7f61dd1";
      dir = "mare-v1.3.0-x86_64-unknown-linux-musl";
    };
    aarch64-linux = {
      url = "https://github.com/signalridge/mare/releases/download/v1.3.0/mare-v1.3.0-aarch64-unknown-linux-musl.tar.gz";
      sha256 = "40a01b522f88f4b20be06411e9295d81b1dc7c855527e983a06ad0052e080daf";
      dir = "mare-v1.3.0-aarch64-unknown-linux-musl";
    };
    x86_64-darwin = {
      url = "https://github.com/signalridge/mare/releases/download/v1.3.0/mare-v1.3.0-x86_64-apple-darwin.tar.gz";
      sha256 = "29973652827f9c6adde3a25c63019ede5bccafad5d5b2375d843a0b875f149bd";
      dir = "mare-v1.3.0-x86_64-apple-darwin";
    };
    aarch64-darwin = {
      url = "https://github.com/signalridge/mare/releases/download/v1.3.0/mare-v1.3.0-aarch64-apple-darwin.tar.gz";
      sha256 = "51207f45cf3f60caa578726bc66704fdea2a09ce64ac5e9f276e24ce2d04180d";
      dir = "mare-v1.3.0-aarch64-apple-darwin";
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
