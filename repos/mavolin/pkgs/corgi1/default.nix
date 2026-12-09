{
  # keep-sorted start
  buildGoModule,
  fetchFromGitHub,
  lib,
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

  meta = {
    description = "Code-generating template engine for Go.";
    longDescription = "Corgi is an HTML template language for Go, inspired by pug (hence the name). Just like pug, corgi also uses code generation to generate its templates.";
    homepage = "http://github.com/mavolin/corgi";
    license = lib.licenses.mit;
    mainProgram = "hashets";
  };
})
