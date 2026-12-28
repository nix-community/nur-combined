{
  sing-box-dashboard,
}:

sing-box-dashboard.overrideAttrs (previousAttrs: {
  pname = previousAttrs.pname + "-beta";
  version = "0-unstable-2026-12-28";

  src = previousAttrs.src.override {
    rev = "17264c8b76f83da4779ebc63360390ef01beda4e";
    hash = "sha256-KEz9QSkQCKWlSAfIVkLi6TbXcUuRpG9pvZ/MdLiuf5c=";
  };

  pnpmDeps = previousAttrs.pnpmDeps.override {
    hash = "sha256-EyDvEKjeXA31r28TmdCI0tiCEDTSCi2FG7l2igitecY=";
  };

  meta = previousAttrs.meta // {
    branch = "dev";
  };
})
