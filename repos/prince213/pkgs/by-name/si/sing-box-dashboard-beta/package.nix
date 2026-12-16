{
  sing-box-dashboard,
}:

sing-box-dashboard.overrideAttrs (previousAttrs: {
  pname = previousAttrs.pname + "-beta";
  version = "0-unstable-2026-12-15";

  src = previousAttrs.src.override {
    rev = "09483aae20603d692cb86a33a7f5043b59a9ee16";
    hash = "sha256-Kb1L6WVTGA/KB/+WL4gxUbtQk1H9A/Z23syWgSaNjlI=";
  };

  pnpmDeps = previousAttrs.pnpmDeps.override {
    hash = "sha256-EyDvEKjeXA31r28TmdCI0tiCEDTSCi2FG7l2igitecY=";
  };

  meta = previousAttrs.meta // {
    branch = "dev";
  };
})
