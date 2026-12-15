{
  lib,
  fetchFromGitHub,
  rustPlatform,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "kodama";
  version = "1.4.2";

  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "kodama-community";
    repo = "kodama";
    tag = "v${finalAttrs.version}";
    hash = "sha256-7AXYElFqk+XIaGoQJy/tfrOHCD0ULVWMDPTOw3wf6mA=";
  };

  cargoHash = "sha256-qSXBfmJawyZBtxj893suzHHDWGLzrO/AP6bW+HOkzUk=";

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
