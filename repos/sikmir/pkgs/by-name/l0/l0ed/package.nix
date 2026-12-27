{
  lib,
  buildGoModule,
  fetchFromGitHub,
}:

buildGoModule (finalAttrs: {
  pname = "l0ed";
  version = "0.1.1";

  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "sikmir";
    repo = "l0ed";
    tag = "v${finalAttrs.version}";
    hash = "sha256-Va1vIIC8o/+3IdUjDovW65aD+CjyJrt5SISK15MZPeM=";
  };

  vendorHash = null;

  ldflags = [
    "-s"
    "-X main.version=${finalAttrs.version}"
  ];

  meta = {
    description = "Level0 for the terminal";
    homepage = "https://github.com/sikmir/l0ed";
    license = lib.licenses.isc;
    mainProgram = "l0ed";
    maintainers = [ lib.maintainers.sikmir ];
  };
})
