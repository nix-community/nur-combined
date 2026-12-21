{
  sing-box-dashboard,
}:

sing-box-dashboard.overrideAttrs (previousAttrs: {
  pname = previousAttrs.pname + "-beta";
  version = "0-unstable-2026-12-21";

  src = previousAttrs.src.override {
    rev = "321e3a94e29dc6b4f9b43e5f590efa9a5da26e28";
    hash = "sha256-7WZkjsRehACzTdMakJ075wvaP1ZjvpLaENNj2dzfWPE=";
  };

  pnpmDeps = previousAttrs.pnpmDeps.override {
    hash = "sha256-EyDvEKjeXA31r28TmdCI0tiCEDTSCi2FG7l2igitecY=";
  };

  meta = previousAttrs.meta // {
    branch = "dev";
  };
})
