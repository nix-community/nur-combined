{
  # keep-sorted start
  buildGoModule,
  fetchFromGitHub,
  # keep-sorted end
}:
buildGoModule (finalAttrs: {
  pname = "hashets";
  version = "1.3.0";
  src = fetchFromGitHub {
    owner = "mavolin";
    repo = finalAttrs.pname;
    rev = "v${finalAttrs.version}";
    hash = "sha256-jXoROIjv2vuP1l8c/X5tOVDQ+EKN1R9a0BqWqK0Vf5k=";
  };
  vendorHash = "sha256-+PxkdVg2Q6PuCujG4bbisDi0CnojjmpJmgYGCcRLcLc=";
})
