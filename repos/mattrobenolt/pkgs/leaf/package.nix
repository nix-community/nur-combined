{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  alsa-lib,
}:

let
  versionData = builtins.fromJSON (builtins.readFile ./hashes.json);
  inherit (versionData) version hashes;

  # The Rex plugin is compiled into the binary with include_str!, but the
  # release tarball only holds the binary. Fetch the same file from the tag
  # so home-manager can install a plugin that matches this leaf.
  rexPlugin = fetchurl {
    url = "https://raw.githubusercontent.com/DeepanshuMishraa/leaf/v${version}/lua/leaf/init.lua";
    hash = versionData.rexPlugin;
  };

  targets = {
    "x86_64-linux" = "x86_64-unknown-linux-gnu";
    "aarch64-linux" = "aarch64-unknown-linux-gnu";
    "x86_64-darwin" = "x86_64-apple-darwin";
    "aarch64-darwin" = "aarch64-apple-darwin";
  };

  target =
    targets.${stdenv.hostPlatform.system}
      or (throw "Unsupported system: ${stdenv.hostPlatform.system}");
in
stdenv.mkDerivation {
  pname = "leaf";
  inherit version;

  src = fetchurl {
    url = "https://github.com/DeepanshuMishraa/leaf/releases/download/v${version}/leaf-${target}.tar.gz";
    hash =
      hashes.${stdenv.hostPlatform.system}
        or (throw "Missing leaf hash for system ${stdenv.hostPlatform.system}");
  };

  sourceRoot = ".";

  # The Linux build links libasound and libgcc_s, and asks for
  # /lib64/ld-linux-x86-64.so.2, which NixOS does not have.
  nativeBuildInputs = lib.optionals stdenv.hostPlatform.isLinux [
    autoPatchelfHook
  ];

  buildInputs = lib.optionals stdenv.hostPlatform.isLinux [
    alsa-lib
    stdenv.cc.cc.lib
  ];

  installPhase = ''
    runHook preInstall

    install -D -m755 leaf $out/bin/leaf
    install -D -m644 ${rexPlugin} $out/share/leaf/rex/init.lua

    runHook postInstall
  '';

  meta = with lib; {
    description = "Read PDFs, EPUBs, markdown and web articles in the terminal, and review diffs and pull requests";
    homepage = "https://leaf.dipxsy.app/";
    license = licenses.mit;
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
      "x86_64-darwin"
      "aarch64-darwin"
    ];
    maintainers = [ ];
    mainProgram = "leaf";
    sourceProvenance = [ sourceTypes.binaryNativeCode ];
  };
}
