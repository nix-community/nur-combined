{
  lib,
  rustPlatform,
  fetchFromGitHub,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "gengo";
  version = "0.15.2";

  src = fetchFromGitHub {
    owner = "spenserblack";
    repo = "gengo";
    tag = "v${finalAttrs.version}";
    hash = "sha256-Rm5lRJY+Q9/13IyEhdO8cUsKLxzzkZLtedgWn+Wp2eU=";
  };

  cargoHash = "sha256-KtpPd0v5Rczu58t3P6EwUhCdek/zcnCIJ7U99OYongI=";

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
