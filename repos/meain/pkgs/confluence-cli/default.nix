{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
}:

buildNpmPackage rec {
  pname = "confluence-cli";
  version = "2.31.4";

  src = fetchFromGitHub {
    owner = "pchuri";
    repo = "confluence-cli";
    rev = "v${version}";
    hash = "sha256-nJWbPDOiIyEQ8krdsEmHvCiPtPikwFWDP5Kr+Z9JBek=";
  };

  npmDepsHash = "sha256-tMnORKLGtXf/EDMUEQLEJbSompbnv+QI/E3iaXEnoMw=";

  dontNpmBuild = true;

  meta = {
    description = "A powerful command-line interface for Atlassian Confluence";
    homepage = "https://github.com/pchuri/confluence-cli";
    license = lib.licenses.mit;
    maintainers = with lib.maintainers; [ meain ];
    mainProgram = "confluence";
  };
}
