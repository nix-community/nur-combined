{
  sing-box-dashboard,
}:

sing-box-dashboard.overrideAttrs (previousAttrs: {
  pname = previousAttrs.pname + "-beta";
  version = "0-unstable-2026-12-30";

  src = previousAttrs.src.override {
    rev = "54b276640bdbb0ad26845d44f1bf59f206b60514";
    hash = "sha256-fxIZ8hHH6lVyLR8FourJ9tXNwM+czqMHaf62lDux7p8=";
  };

  pnpmDeps = previousAttrs.pnpmDeps.override {
    hash = "sha256-EyDvEKjeXA31r28TmdCI0tiCEDTSCi2FG7l2igitecY=";
  };

  meta = previousAttrs.meta // {
    branch = "dev";
  };
})
