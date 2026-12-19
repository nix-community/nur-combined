{
  sing-box-dashboard,
}:

sing-box-dashboard.overrideAttrs (previousAttrs: {
  pname = previousAttrs.pname + "-beta";
  version = "0-unstable-2026-12-17";

  src = previousAttrs.src.override {
    rev = "3cc290cc372f06e2da8ae7ecbbe7b754ee17894a";
    hash = "sha256-E4n7hoeqboyOAXJ1IN6Umstrg0l9qAxhrxIV+cZVP5Q=";
  };

  pnpmDeps = previousAttrs.pnpmDeps.override {
    hash = "sha256-EyDvEKjeXA31r28TmdCI0tiCEDTSCi2FG7l2igitecY=";
  };

  meta = previousAttrs.meta // {
    branch = "dev";
  };
})
