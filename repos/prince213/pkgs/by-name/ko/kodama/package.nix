{
  lib,
  fetchFromGitHub,
  rustPlatform,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "kodama";
  version = "1.4.0";

  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "kodama-community";
    repo = "kodama";
    tag = "v${finalAttrs.version}";
    hash = "sha256-MgP43PiowHcvDimDlafJMUqnjGUgY3TZV7PzLJ3fKtw=";
  };

  cargoHash = "sha256-PUh/pN1/doG/6+b/G4RPAH6p5iR9/qCnRwIijmNck8A=";

  # flaky
  checkFlags = [
    "--skip=cli::upgrade_hint::tests::test_check_outdated_with_hints_once_per_file_state"
  ];

  meta = {
    description = "Typst-friendly static Zettelkästen site generator";
    homepage = "https://github.com/kodama-community/kodama";
    downloadPage = "https://github.com/kodama-community/kodama/releases";
    changelog = "https://github.com/kodama-community/kodama/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.gpl3Only;
    maintainers = with lib.maintainers; [ prince213 ];
  };
})
