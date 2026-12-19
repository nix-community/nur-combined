{
  lib,
  sources,
  pnpm_12,
  fetchPnpmDeps,
  rustPlatform,
  callPackage,
}:

let
  pnpm = pnpm_12;
  srcInfo = lib.importJSON ./src-info.json;
  open-orpheus = callPackage ./package.nix { };
in
open-orpheus.overrideAttrs (
  final: prev: {
    inherit (sources) src;
    version = lib.removePrefix "v" sources.version;

    pnpmDeps = fetchPnpmDeps {
      inherit (final) pname version src;
      inherit pnpm;
      fetcherVersion = 4;
      hash = srcInfo.hash;
    };

    # Git dependency hashes come from the upstream Cargo.lock.
    cargoDeps = rustPlatform.importCargoLock sources.cargoLock."Cargo.lock";

    passthru = (prev.passthru or { }) // {
      # Regenerates src-info.json after nvfetcher bumps the source.
      updateScript = [ ./update.sh ];
    };
  }
)
