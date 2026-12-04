{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
}:

buildNpmPackage rec {
  pname = "defuddle";
  version = "0.19.13";

  src = fetchFromGitHub {
    owner = "kepano";
    repo = "defuddle";
    rev = version;
    hash = "sha256-8Y2EJdttRZQBsalUjmpWPxkq9JmRbShhsauD3j8x7/g=";
  };

  npmDepsHash = "sha256-yHBpI9+RIjv5wB20JznNlrKFxLa5d8Bm8CqTuSTfv0Y=";

  # jsdom is a peerDependency needed at runtime for the CLI
  dontNpmPrune = true;

  meta = {
    description = "Extract the main content from web pages";
    homepage = "https://github.com/kepano/defuddle";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ meain ];
    mainProgram = "defuddle";
  };
}
