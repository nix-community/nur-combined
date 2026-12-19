{
  lib,
  fetchFromGitHub,
  rustPlatform,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "kodama";
  version = "1.5.0";

  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "kodama-community";
    repo = "kodama";
    tag = "v${finalAttrs.version}";
    hash = "sha256-lJCwsemczelW32qUT9edOthsfW/VlX6fIC+QyYZzRBc=";
  };

  cargoHash = "sha256-gBLkdfL0iuIvvgu6OqtyJO0h1L3Hh6WYZ6Ntu6k6SMs=";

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
