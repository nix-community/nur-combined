{
  sing-box-dashboard,
}:

sing-box-dashboard.overrideAttrs (previousAttrs: {
  pname = previousAttrs.pname + "-beta";
  version = "0-unstable-2026-12-14";

  src = previousAttrs.src.override {
    rev = "5e8cb5aa97eff0d79cf94a913291d02f81890ed9";
    hash = "sha256-fuwEyn2QpJRnEA13FsTaFRw72N41Ayj/iDezv8AseYI=";
  };

  pnpmDeps = previousAttrs.pnpmDeps.override {
    hash = "sha256-MCld/J2LBtAz2bS00ICjCQN/QPXlLDKwzEGtFwlEl8c=";
  };

  meta = previousAttrs.meta // {
    branch = "dev";
  };
})
