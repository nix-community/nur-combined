{
  lib,
  rustPlatform,
  fetchFromGitHub,
  python3,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "md2ansi";
  version = "1.0.0";

  src = fetchFromGitHub {
    owner = "bkisonka";
    repo = "md2ansi";
    tag = "v${finalAttrs.version}";
    hash = "sha256-KGuFucNNht/DkmQd/fea7BidwigcQqzZee4cpfHXjCE=";
  };

  cargoHash = "sha256-AXvxQWE083NMMyVUvd8cR/R4Xke9SGnIi1Ez4esztRs=";

  nativeCheckInputs = [ python3 ];

  meta = {
    description = "Markdown → ANSI for the terminal";
    homepage = "https://github.com/bkisonka/md2ansi";
    license = lib.licenses.mit;
    maintainers = [ lib.maintainers.sikmir ];
  };
})
