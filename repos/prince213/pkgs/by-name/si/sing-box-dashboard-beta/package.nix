{
  sing-box-dashboard,
}:

sing-box-dashboard.overrideAttrs (previousAttrs: {
  pname = previousAttrs.pname + "-beta";
  version = "0-unstable-2026-12-05";

  src = previousAttrs.src.override {
    rev = "ed54661d6d61699bae24eeddaf83594c05e9c868";
    hash = "sha256-R8QgJCTy1/KqTvEsz06GT4a+0RsKcmcpfv8TzbqW8TQ=";
  };

  pnpmDeps = previousAttrs.pnpmDeps.override {
    hash = "sha256-MCld/J2LBtAz2bS00ICjCQN/QPXlLDKwzEGtFwlEl8c=";
  };

  meta = previousAttrs.meta // {
    branch = "dev";
  };
})
