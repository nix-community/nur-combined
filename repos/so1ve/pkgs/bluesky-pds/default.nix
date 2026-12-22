{
  bluesky-pds,
  callPackage,
  fetchPnpmDeps,
  pnpm_10,
  source ? callPackage ./source.nix { },
}:

bluesky-pds.overrideAttrs (
  finalAttrs: _: {
    inherit (source) version src;

    pnpmDeps = fetchPnpmDeps {
      inherit (finalAttrs)
        pname
        version
        src
        sourceRoot
        ;
      pnpm = pnpm_10;
      fetcherVersion = 4;
      hash = source.pnpmDepsHash;
    };
  }
)
