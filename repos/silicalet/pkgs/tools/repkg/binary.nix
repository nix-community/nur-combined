{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
  icu,
  lttng-ust,
  openssl,
  zlib,
}:

let
  sources = {
    x86_64-linux = import ./sources/x86_64-linux.nix;
    aarch64-linux = import ./sources/aarch64-linux.nix;
  };
  source =
    sources.${stdenv.hostPlatform.system}
      or (throw "repkg-bin is unsupported on ${stdenv.hostPlatform.system}");
  inherit (source) version;
  binary = "repkg-linux-${if stdenv.hostPlatform.isAarch64 then "arm64" else "x64"}";
  # .NET loads ICU and OpenSSL with dlopen at runtime.
  runtimeLibraries = [
    icu
    openssl
  ];
  license = fetchurl {
    url = "https://raw.githubusercontent.com/addallno/repkg-ng/v${version}/LICENSE";
    hash = "sha256-N4yu7HQfz8FiLXh6a8x70I8fMDVgExqicEZrN8aEQrc=";
  };
in
stdenv.mkDerivation {
  pname = "repkg-bin";
  inherit version;

  src = fetchurl {
    inherit (source) url hash;
  };

  dontUnpack = true;

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
  ];
  buildInputs = [
    stdenv.cc.cc.lib
    lttng-ust
    zlib
  ]
  ++ runtimeLibraries;

  dontBuild = true;
  dontStrip = true;

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/lib/repkg" "$out/bin"
    tar -xzf "$src" -C "$out/lib/repkg"
    chmod +x "$out/lib/repkg/${binary}"

    # .NET links its optional tracing provider against the old LTTng SONAME.
    patchelf --replace-needed liblttng-ust.so.0 liblttng-ust.so.1 \
      "$out/lib/repkg/libcoreclrtraceptprovider.so"

    # Keep the self-contained .NET runtime and RePKG.dll beside the apphost.
    makeWrapper "$out/lib/repkg/${binary}" "$out/bin/repkg" \
      --prefix LD_LIBRARY_PATH : "${lib.makeLibraryPath runtimeLibraries}"

    install -Dm444 "$out/lib/repkg/THIRD-PARTY-NOTICES.txt" \
      "$out/share/doc/repkg-bin/THIRD-PARTY-NOTICES.txt"
    install -Dm444 ${license} "$out/share/licenses/repkg-bin/LICENSE"

    runHook postInstall
  '';

  doInstallCheck = stdenv.buildPlatform.canExecute stdenv.hostPlatform;
  installCheckPhase = ''
    runHook preInstallCheck
    # RePKG prints both version and help to stderr.
    "$out/bin/repkg" --version 2>&1 | grep -F 'RePKG ${version}'
    "$out/bin/repkg" --help 2>&1 | grep -F 'extract'
    runHook postInstallCheck
  '';

  meta = {
    description = "Wallpaper Engine PKG/TEX packer, extractor and converter";
    homepage = "https://github.com/addallno/repkg-ng";
    changelog = "https://github.com/addallno/repkg-ng/releases/tag/v${version}";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    mainProgram = "repkg";
    platforms = builtins.attrNames sources;
  };
}
