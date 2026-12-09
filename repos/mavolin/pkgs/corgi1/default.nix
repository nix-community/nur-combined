{
  # keep-sorted start
  buildGoModule,
  fetchFromGitHub,
  # keep-sorted end
}:
buildGoModule (finalAttrs: {
  pname = "corgi";
  version = "1.0.3";
  src = fetchFromGitHub {
    owner = "mavolin";
    repo = finalAttrs.pname;
    rev = "v${finalAttrs.version}";
    hash = "sha256-lSXXTwnWr8aVV+z0z8AkaYKYqxyumkYY44Q9xUfDoDE=";
  };
  ldflags = [
    "-X github.com/mavolin/corgi/internal/meta.Version=${finalAttrs.version}"
  ];
  vendorHash = "sha256-UJ+4XegbLRta4Dl2e2CNkS1Fyx4N3jwGK4rS0gdat7c=";
})
