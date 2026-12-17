{
  lib,
  stdenvNoCC,
  fetchurl,
}:

let
  sources = {
    x86_64-linux = import ./sources/x86_64-linux.nix;
  };
  source =
    sources.${stdenvNoCC.hostPlatform.system}
      or (throw "anneal-bin is unsupported on ${stdenvNoCC.hostPlatform.system}");
  archiveName = "anneal-toolchain-linux-x86_64.tar.zst";
in
stdenvNoCC.mkDerivation {
  pname = "anneal-bin";
  inherit (source) version;

  src = fetchurl {
    inherit (source) url hash;
  };

  dontUnpack = true;
  dontBuild = true;
  dontFixup = true;

  installPhase = ''
    runHook preInstall
    install -Dm444 "$src" "$out/share/anneal/${archiveName}"
    runHook postInstall
  '';

  meta = {
    description = "Prebuilt Anneal x86_64 Linux toolchain archive (cargo-anneal CLI not included)";
    longDescription = ''
      Prebuilt omnibus toolchain archive from the official Anneal release. This
      package contains only the archive; it does not provide the cargo-anneal
      CLI. On NixOS the archive binaries require a standard glibc dynamic loader
      path, for example through nix-ld or an FHS environment.
    '';
    homepage = "https://github.com/google/anneal";
    changelog = "https://github.com/google/anneal/releases/tag/anneal-v${source.version}";
    license = with lib.licenses; [
      bsd2
      asl20
      mit
    ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = builtins.attrNames sources;
  };
}
