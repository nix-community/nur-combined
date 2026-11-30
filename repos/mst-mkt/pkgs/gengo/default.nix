{
  lib,
  rustPlatform,
  fetchFromGitHub,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "gengo";
  version = "0.15.1";

  src = fetchFromGitHub {
    owner = "spenserblack";
    repo = "gengo";
    tag = "v${finalAttrs.version}";
    hash = "sha256-YVMO+Xk3Rf+LkoDNZ4UXcMT0eB5RKoHVzxNP1bIt1FE=";
  };

  cargoHash = "sha256-yT7N4VC0JySs0ziEyD7BSLhNYgUpq6nWVGfT38cFJoA=";

  buildAndTestSubdir = "gengo-bin";

  # these tests analyze the gengo checkout itself via its test/javascript
  # git ref, which the release tarball does not contain
  checkFlags = [
    "--skip=test_color_javascript_repo"
    "--skip=test_color_breakdown_javascript_repo"
    "--skip=test_json_output_on_javascript_repo"
  ];

  meta = {
    description = "Linguist-inspired language classifier with multiple file source handlers";
    homepage = "https://github.com/spenserblack/gengo";
    changelog = "https://github.com/spenserblack/gengo/releases/tag/v${finalAttrs.version}";
    license = with lib.licenses; [
      mit
      asl20
    ];
    mainProgram = "gengo";
  };
})
