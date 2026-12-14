{
  lib,
  fetchFromGitHub,
  rustPlatform,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "kodama";
  version = "1.4.1";

  __structuredAttrs = true;

  src = fetchFromGitHub {
    owner = "kodama-community";
    repo = "kodama";
    tag = "v${finalAttrs.version}";
    hash = "sha256-fvKSzBzCN8N77FRTmwcBUdMpFwedCjd39X1rok9KGDc=";
  };

  cargoHash = "sha256-uYp0424YFsjytDDwdhtf2xpSrgnGt3bIGiEYK7rURwg=";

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
