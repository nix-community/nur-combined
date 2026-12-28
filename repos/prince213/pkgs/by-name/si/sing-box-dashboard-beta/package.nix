{
  sing-box-dashboard,
}:

sing-box-dashboard.overrideAttrs (previousAttrs: {
  pname = previousAttrs.pname + "-beta";
  version = "0-unstable-2026-12-28";

  src = previousAttrs.src.override {
    rev = "1642ffad2a6f3db13782ada452c9f581dad8a711";
    hash = "sha256-lhvFWMHAbzjyqi8PkBCTEu/XofY0R3ICVCt7GOJj8gY=";
  };

  pnpmDeps = previousAttrs.pnpmDeps.override {
    hash = "sha256-EyDvEKjeXA31r28TmdCI0tiCEDTSCi2FG7l2igitecY=";
  };

  meta = previousAttrs.meta // {
    branch = "dev";
  };
})
